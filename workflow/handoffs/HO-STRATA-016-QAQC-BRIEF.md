# HO-STRATA-016 — QAQC brief (handoff-only execution)

**Mode:** `handoff-only` (DEC-051). You are the **QAQC reviewer**. There is no
subagent and no API seat; you run this brief in your own tool.

**Read this first:** the contract is `workflow/HANDOFF_CONTRACT.md` §8 (QAQC).
The record is `workflow/handoffs/HO-STRATA-016.md`. The evidence is
`workflow/evidence/HO-STRATA-016/`.

---

## 1. Role and hard rules

You are an **independent reviewer**. You do not modify code, tests, docs,
configuration, or the handoff.

- You write **one** file: `workflow/reports/qaqc/HO-STRATA-016-qaqc.md`.
- If the verdict is **FAIL**, you also write
  `workflow/handoffs/RW-HO-STRATA-016-1.md` naming the failed criterion, the
  exact evidence, and the required fix. No scope expansion.
- **Do not trust stored digests.** Re-hash and re-run. The coder's output is a
  claim, not a result.
- **Do not "fix" a number to make a gate pass.** A mismatch is a finding.
- End your report with the statement in §10.
- Record the **executor model** at the top of the report. It must not be a Qwen
  model: the coder ran on `alibaba-token-plan/qwen3.8-flash` (DEC-049), and QAQC
  must use a different family (MODEL_POLICY R4).

## 2. Context

HO-STRATA-016 is **DeepSeek S5**: the first handoff that may claim **support**
for DeepSeek-MoE-16B. S4a/S4b proved the arithmetic (block 0 and MoE blocks
1–27 within 1.57e-04 of an exact-f32 reference) but used **teacher forcing**,
which cannot see the engine's own trajectory. S5's gate is the end-to-end
**token** comparison: 3 prompts × 16 greedy tokens, engine vs the Q4_K oracle,
zero mismatches allowed. KL against the exact-f32 model is a secondary ceiling
(DEC-047). The flip (DEC-048) must be honest in both directions: a build with
the engine runs the family and says so; a build without it refuses by name.

**Profile (one profile per claim):** gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 /
ROCm 10.1 / DeepSeek-MoE-16B Q4_K_M / greedy / 16 tokens / 3 prompts.

## 3. Target (pinned)

| Item | Value |
|---|---|
| Workflow repo | `/home/kupipi/Documents/git/gfx1150-inference` |
| Workflow branch | `wp/strata-016-deepseek-s5` |
| Coder commit | **`6adab78`** (the `CODER_DONE` state commit) |
| Workflow base | `main` @ `8abcb3b` |
| Strata repo | `/home/kupipi/Documents/git/strata` |
| Strata branch | `strata-016-deepseek-s5` @ **`3c2f89555`** |
| Strata base | `e2e7e1b` |
| Patch | `workflow/evidence/HO-STRATA-016/patches/0004-s5-tokens.patch` |

**Out of scope for the scope check:** the branch head has four architect-only
parking commits (`e90dd6e`, `85b65cf`, `2ea1b1b`, `fe136d6`) that add DEC-049/050
and the session handoff. Review the coder diff `8abcb3b..6adab78`; note the four
commits only if they touch anything other than workflow docs.

## 4. Scope / out of scope

**In scope:** AC-1…AC-13 of HO-STRATA-016 §4; the diff `8abcb3b..6adab78` and
Strata `e2e7e1b..3c2f89555`; the evidence bundle.

**Out of scope:** changing the arithmetic, the prompts, the reference pack, the
greedy rule, or the token count; any new dependency; performance or GTT claims
(that is S6); OLMoE, `qwen4exp`/`qwen35moe` behaviour beyond the regression.

## 5. Inputs

| Input | Path | Check |
|---|---|---|
| Signed binary | `strata/build-hip/strata` | `sha256sum` = `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` |
| Q4_K pack | `workflow/evidence/HO-STRATA-016/manifest.md` §2 | hash matches |
| Exact-f32 pack | `/tmp/opencode/deepseek-moe-16b-f32.gguf` | 65.5 GB, present |
| Oracle binary | `/tmp/opencode/oracle_s5` | needs `LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin` (else exit 127) |
| Full-logits dumps | `/tmp/opencode/HO-STRATA-016-dumps/` (12 files) | digests in `hashes-notes.txt` |
| Commands | `workflow/evidence/HO-STRATA-016/commands.log` | raw, with cwd/env |
| Gate | `workflow/tools/check_bundle.py` | `--strict` on the bundle |

## 6. The three rulings

Rule on each, with evidence. These are judgement calls, not just commands.

1. **Is the support claim earned by the token gate, rather than by the KL
   numbers?** The token gate is the only test that exercises the engine's own
   trajectory (its K/V and residual accumulation). Teacher forcing cannot see
   it (audit A15). State whether the evidence supports the DEC-048 flip.
2. **Does DEC-047's absolute KL ceiling let a bad engine through where a
   ratio-to-floor gate would not?** Argue both sides and rule. (DEC-047: mean
   KL(engine‖f32) ≤ 1e-2 nats, no step > 1e-1. The ratio was rejected because
   two different arithmetics have no common floor.)
3. **Is the compile-time flip honest for a build without the engine?** Prove the
   named refusal still fires, and that `--families` /
   `model_family_runs(DeepseekMoe)` are scoped to the engine build. Check both
   `build-deepseek` and `build-hip`.

## 7. Acceptance criteria to re-run

Run from `/home/kupipi/Documents/git/gfx1150-inference` unless stated. Record
the exact command, cwd, exit code, and output file for each.

| # | Criterion | Command (summary) | Expected |
|---|---|---|---|
| **AC-1** | Signed binary + oracles untouched | `sha256sum /home/kupipi/Documents/git/strata/build-hip/strata`; re-hash the f32 dump | `d58ee239…`; `a4c56b9d…` |
| **AC-2** | Reference set exists for 3 prompts | oracle on Q4_K for P1/P2/P3; 16 greedy tokens + full logits; same from f32 | P1 reproduces `8913 13 185 40619 317 …`; P2/P3 recorded |
| **AC-3** | **Token parity — the gate** | engine, 3 × 16 greedy tokens vs Q4_K oracle | **0/48 mismatches** |
| **AC-4** | **KL — absolute ceiling** | KL over 16 steps on the oracle's token sequence | mean ≤ 1e-2, no step > 1e-1 (DEC-047) |
| **AC-5** | Sampler determinism | two runs per prompt; `cmp` token lines and dumps | identical |
| **AC-6** | **The support flip** | `--native` without `--parity-run`; `--families` both builds; refusal in `build-hip` | runs; lists `deepseek` with the engine, not without; refusal exit 2 |
| **AC-7** | `--dump-layers` optional | normal run, no dump flags | exit 0, no dump file |
| **AC-8** | Qwen regression + tests | HO-012 C8 command; `model_family_test`; `gguf_geometry_test` | 32 HO-007 IDs; both exit 0 |
| **AC-9** | Geometry assertions | startup assertion output | 11 fields |
| **AC-10** | Patch measured, exported, applies | `git diff --stat`; `git apply --check` on `baf16363`+`0001…0003` | applies; cumulative stated |
| **AC-11** | Evidence gate | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-016 --strict` | `PASS (73 checks, 0 warnings)` |
| **AC-12** | Carried audit criteria | A12/A14/A18/A10/11/13/16 | each demonstrable |
| **AC-13** | No claim without an artifact | grep every numeric claim in the manifest to a file that contains it | each cites a command + file |

### The 10 commands (from HO-STRATA-016 §13)

1. `sha256sum build-hip/strata` in the Strata repo.
2. `cmake --build build-deepseek --target strata model_family_test gguf_geometry_test -j$(nproc)`; run both tests; exit 0.
3. Oracle references with `LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin`:
   `/tmp/opencode/oracle_s5 --model $PACK --tokens <T> --n 16 --dump-logits-full <out>`
   (P1/P2/P3; f32 likewise).
4. Engine gate: `LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --native $PACK --tokens <T> --max-new 16 --dump-logits-full <out>` ×3; second run `cmp`.
5. `python3 workflow/evidence/HO-STRATA-016/scripts/compute_kl.py …` ×3 → `cmp` to `artifacts/kl_summary.txt`.
6. Flip: the four commands in `commands.log` §AC-6.
7. AC-7 no-dump run; Qwen regression `diff` vs HO-007 `generated-token-ids.txt`.
8. `git worktree add --detach /tmp/<wt> baf16363…; git apply 0001; git apply 0002; git apply 0003; git apply --check patches/0004-s5-tokens.patch`.
9. `python3 workflow/evidence/HO-STRATA-016/scripts/verdict_check.py` → 21/21, PASS.
10. `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-016 --strict` → `PASS (73 checks, 0 warnings)`, byte-identical to `artifacts/check_bundle.txt`.

**If steps run short, prioritise:** AC-1, AC-3, AC-4, AC-6, AC-8, AC-11. For the
rest, inspect the artifacts and say which you re-ran and which you inspected.

## 8. Evidence to return

- The report at `workflow/reports/qaqc/HO-STRATA-016-qaqc.md`.
- A command log: each command, cwd, env, exit code, and output path. Append it
  to the report (§1 table) or as `workflow/reports/qaqc/HO-STRATA-016-commands.log`.
- Raw outputs where the report cites a number. Do not paraphrase a failure.
- The digests you re-computed, next to the claimed ones.

## 9. Guard rails

- Do not edit code, tests, docs, configuration, `STATUS.md`, `DECISIONS.md`, or
  the handoff.
- Do not rebuild `build-hip/` (the signed binary must stay `d58ee239…`).
- Do not tune `check_bundle.py`. `--all` is red **only** on HO-011's two unlisted
  artifacts; that is correct and must not be "fixed".
- Do not accept a mismatch because the margin was small.
- Do not change the prompts, the greedy rule, the reference pack, or the token
  count. These are the four ways this gate could be faked.
- The 12 full-logits dumps are external (`/tmp/opencode/HO-STRATA-016-dumps/`);
  re-hash them, regenerate only if a digest disagrees.
- The A14 closure is in `src/deepseek/ds_engine.cu` @ `3c2f89555`; the kernel
  digests being identical `e2e7e1b → 3c2f89555` is the arithmetic-untouched proof.

## 10. Report format (write exactly this)

```markdown
# QAQC report — HO-STRATA-016

| Field | Value |
|---|---|
| Handoff | HO-STRATA-016 |
| Reviewer | <name> |
| Executor model | <provider/model — not Qwen> |
| Date (UTC) | |
| Verdict | PASS / FAIL |
| Scope reviewed | 8abcb3b..6adab78; Strata e2e7e1b..3c2f89555 |

## 1. Acceptance criteria re-run

| # | Criterion | Command run (cwd, env) | Observed (raw) | Pass? |
|---|---|---|---|---|
| AC-1 | | | | |

## 2. Rulings

| # | Question | Ruling | Evidence (file:line / output) | Confidence |
|---|---|---|---|---|
| 1 | Support claim earned by the token gate? | | | |
| 2 | DEC-047 ceiling: too permissive? | | | |
| 3 | Compile-time flip honest? | | | |

## 3. Diff and guard-rail review

- [ ] Diff within scope; no unrelated files.
- [ ] No new dependency.
- [ ] No secrets in the diff, logs, or evidence.
- [ ] No skip hidden as a pass.
- [ ] Evidence matches the commands run.
- [ ] Signed binary untouched; `build-hip/` not rebuilt.

## 4. Findings (severity order)

| # | Severity | Finding | Evidence | Required action |
|---|---|---|---|---|

## 5. Verdict and next state

- PASS → `AUDIT_REVIEW`; attach this report and the evidence path.
- FAIL → `REWORK`; create `RW-HO-STRATA-016-1.md` with the failed criteria.

## 6. Statement

I did not modify code, tests, docs, or configuration. This report is the only
artifact I wrote.
```

## 11. Stop conditions

- **A command cannot run** (missing file, no GPU, wrong branch): record
  `BLOCKED` with the exact error and stop. Do not mark PASS.
- **A criterion fails:** record `FAIL` with the exact output; do not fix it.
- **A token mismatch:** report the step, both tokens, the top-2 margins at that
  step for both models, and what the exact-f32 oracle produces at that step
  (HO-STRATA-016 §1.1). The architect decides.
- **Scope looks wrong** (files outside the diff): record it as a finding; do not
  expand the review.

## 12. First action

```sh
cd /home/kupipi/Documents/git/gfx1150-inference
git log --oneline -1
git status -sb
sha256sum /home/kupipi/Documents/git/strata/build-hip/strata
```

Then AC-3 (the token gate). Report the result before the KL work.
