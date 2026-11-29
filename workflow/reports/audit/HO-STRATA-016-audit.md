# Audit report — HO-STRATA-016

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-016 (DeepSeek S5 — exact token parity, KL, and the support claim) |
| **Reviewer** | Auditor (`auditor` subagent) — model **`opencode-go/minimax-m3.1-flash`** (family `minimax`; seat confirmed by `python3 workflow/check_model_policy.py --strict` → `PASS: role-model exclusivity holds (R1, R2, R4, R6)`, auditor = `opencode-go/minimax-m3.1-flash`) |
| **Date (UTC)** | 2026-11-29T20:52Z |
| **Verdict** | **FAIL** → `REWORK` (`RW-HO-STRATA-016-1`) |
| **Evidence reviewed** | `workflow/evidence/HO-STRATA-016/` |
| **QAQC report** | `workflow/reports/qaqc/HO-STRATA-016-qaqc.md` (QAQC, `opencode-go/glm-5.3-flash`, PASS; **transcribed by the architect** — see §6) |
| **Pinned target reviewed** | workflow `wp/strata-016-deepseek-s5` @ **`6adab78`** (base `8abcb3b`) · Strata `strata-016-deepseek-s5` @ **`3c2f89555`** (base `e2e7e1b`) |
| **Scope of the FAIL** | **One criterion only: the negative direction of AC-6 (the support flip).** Everything else is verified PASS and is **not** in rework. |

> **Summary for the architect.** The load-bearing evidence for the support claim
> is sound: I independently reproduced the token gate (**0/48 mismatches**), the KL
> tables (byte-identical), the bundle gates (73/0), the guard rails, and the
> positive half of the flip. What is **not** proven is the *negative* half of
> AC-6 — "in a build **without** the engine, the named refusal still fires — prove
> it" (§1.4 item 4; DEC-048). The artifact offered for it
> (`artifacts/flip.txt`, `build-hip/strata`) is a **stale binary that predates the
> DeepSeek family recognition**, so the check **cannot fail** and is therefore
> vacuous. The fix is evidence-only and cheap. Details in §3.1.

---

## 1. Evidence verification

- [x] **Manifest complete; commands reproducible.**
  `manifest.md`, `commands.log`, `test-output.txt`, `artifacts/` (28 files),
  `scripts/` (4), `patches/` (2), `hashes.txt`, `hashes-notes.txt` are all
  present. `commands.log` carries cwd, env and exit codes for every command
  (DEC-041 §2 capture ordering). `comm` over the bundle tree vs `hashes.txt`
  leaves exactly one file unlisted — `hashes.txt` itself (self-reference) — so
  the manifest is complete.
- [x] **Hashes match what is on disk.** `sha256sum -c workflow/evidence/HO-STRATA-016/hashes.txt` → **44/44 OK, 0 failed** (includes the four cross-handoff reference files: HO-007 Qwen IDs, HO-010 `run1.txt` + parity table, HO-014 f32 dump, HO-014 `oracle_nodes.cpp`).
- [x] **External dumps match `hashes-notes.txt`.** All 12 files in
  `/tmp/opencode/HO-STRATA-016-dumps/` are present at 6,553,600 bytes and every
  SHA-256 equals the recorded digest (engine ×3 + run2 ×3, q4k ×3, f32 ×3). The
  engine run1/run2 pairs are equal by digest, as claimed — and both files exist
  independently.
- [x] **External inputs re-hashed by me:** Q4_K_M pack `f00ecd83d2fc…30f5` ✓ ·
  exact-f32 pack `8cd778a7fd6a…91f27` ✓ · oracle harness `a9575ffd3ae6…691d169` ✓
  · `build-deepseek/strata` `8b84f55a8332…ae432` ✓ · signed `build-hip/strata`
  `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` ✓
  (mtime **2026-11-15 18:49**, i.e. never rebuilt — guard rail honoured) ·
  HO-014 f32 dump `a4c56b9d9189…fc49` ✓.
- [x] **Outputs raw; failures/skips kept verbatim.** `test-output.txt` (392
  lines) contains every AC block (AC-1, 3, 4, 5, 6/9/12, 7, 8×3, 10 ×2,
  margins, AC-12) with no `FAIL`/`skip`/error line dropped; the only matches for
  those words are the literal strings `none FAIL` and `failures: 0`. The
  deliberate non-zero exit (the `build-hip` refusal, exit 2) is kept with its
  exit code.
- [x] **Environment recorded and correct.** I re-ran each: `7.0.0-42-generic` ✓ ·
  `Python 3.14.10` ✓ · `cmake 3.28.3` ✓ · `gcc 13.3.0` ✓ · `HIP 7.16.26385-0000000`
  / `AMD clang 24.0.0git` ✓ · ROCm 10.1 at `/opt/rocm/core-10.1` ✓ (the two
  `LD_LIBRARY_PATH` values are documented in manifest §5 and used in
  `commands.log`). Profile line (gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 /
  DeepSeek-MoE-16B Q4_K_M / greedy / 16 tokens / 3 prompts) is stated once and
  holds for every number in the bundle.
- [x] **No secrets.** `check_bundle --strict` → `PASS B7-secrets`; my own
  credential-pattern scan over `git diff 8abcb3b..6adab78` and over the bundle
  returns only the two lines that *assert* the absence of secrets.
- [x] **Bundle gates re-run by me:** `python3 workflow/tools/check_bundle.py
  workflow/evidence/HO-STRATA-016 --strict` → `RESULT: PASS (73 checks, 0
  warnings)`, **byte-identical** to `artifacts/check_bundle.txt` (the DEC-041 §2
  fixed point is real). `scripts/verdict_check.py` → `checks: 21, failures: 0`,
  `RESULT: PASS`.

### 1.1 Independent re-derivation of the gate (not taken on trust)

- **Token gate (AC-3):** read `artifacts/runs/{engine,q4k,f32}_p{1,2,3}_tokens.txt`
  directly — engine == Q4_K oracle == f32 oracle for all 3 prompts × 16 greedy
  tokens = **0/48 mismatches**; engine run2 identical. P1 also equals the signed
  HO-010 `run1.txt` (`8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317
  254 6077 280`). ✔
- **KL (AC-4):** I re-ran the committed `scripts/compute_kl.py` against the
  external dumps — the three outputs are **byte-identical** to
  `artifacts/runs/kl_p{1,2,3}.txt`. Gated curve `KL(engine‖f32)`:
  P1 mean 6.423478e-07 / max 5.986760e-06; P2 2.939280e-09 / 1.749473e-08;
  P3 1.190731e-08 / 3.725756e-08 — inside the DEC-047 ceiling (mean ≤ 1e-2, no
  step > 1e-1) by 4–5 orders of magnitude. The context curves
  (engine‖Q4_K, Q4_K‖f32; peaks 3.195585e-01 / 3.320389e-01) are reported and
  **not** gated, as DEC-047 requires. ✔
- **Flip, positive direction (AC-6):** live, `./build-deepseek/strata --families`
  → `qwen4exp qwen35moe deepseek` (exit 0) ✔; `artifacts/flip.txt` shows
  `--native` running **without** `--parity-run` and emitting P1's tokens with the
  11 geometry fields `ok` and the block-0 assertion `21 positions … 0.000000e+00
  ok` ✔.
- **Guard rails:** `git diff --stat e2e7e1b..3c2f89555` → 5 files, +181/−57 and
  `baf16363..3c2f89555` → 15 files, +1,782/−33 — identical to the manifest and
  to `artifacts/patch-stat.txt`. The five touched Strata files are
  `CMakeLists.txt`, `include/strata/artifact/model_family.hpp`,
  `src/deepseek/ds_engine.cu`, `src/program/generate.cpp`,
  `tests/core/model_family_test.cpp` — **no** `src/core/**`, **no**
  `src/qwen35/**`, **no** tokenizer, **no** merged prior bundle, **no**
  `DECISIONS.md`/`STATUS.md`/`.opencode/**`/`.github/**` from the coder.
  The four kernel files `ds_f32_matvec.cu/.cuh`, `ds_kernels.cu/.cuh` carry
  **identical digests** at `e2e7e1b` and `3c2f89555` (`hashes-notes.txt`), and
  all six engine logits dumps are byte-identical before/after the block-0
  assertion — the arithmetic that produced S4's 1.569942e-04 was not touched.
  No new dependency (the one `CMakeLists.txt` line is a
  `target_compile_definitions` for a test target).
- **The four ways the gate could be faked** (§6): the prompt token IDs, the
  greedy rule (argmax, ties → lowest id, `ds_engine.cu:548`), the reference pack
  and the token count are all as pinned in the handoff; the f32 pack and the
  Q4_K pack are re-hashed above.

---

## 2. Claim and scope audit

- [x] **Every claim cites a command and an output** — with **one exception**, the
  AC-6 "named refusal" wording (§3.1), and **one unsourced number**, the
  manifest's `47.0 GiB device memory total` (§3.3).
- [x] **One profile per claim.** Every number in the bundle is from gfx1150 /
  Radeon 890M / Ryzen AI 9 HX 370 / ROCm 10.1 / DeepSeek-MoE-16B Q4_K_M /
  greedy / 16 tokens / 3 prompts. The manifest §4 explicitly bounds the claim
  to the **f32 GEMV path** (the production quantized GEMM path is not exercised
  and is not claimed) and states that **no perf claim** is made (throughput lines
  in the Qwen transcript are incidental output). ✔
- [x] **Scope matches the handoff; no silent expansion.** The S5 delta is exactly
  greedy sampling + `--dump-logits-full` + optional `--dump-layers` + dispatch
  without `--parity-run` + compile-time-scoped `--families`/`model_family_runs` +
  the A14 block-0 assertion. The A14 assertion is recorded in manifest §4 as a
  **recorded deviation** from DEC-046 condition 2 (which literally names
  `compare_layers.py`), not a silent change. ✔
- [x] **Guard rails respected** (see §1.1). `build-hip/` was not rebuilt
  (mtime Nov 15, hash unchanged); `build-deepseek/` was built into its own
  directory; no prior evidence bundle, `DECISIONS.md`, `STATUS.md`, `.opencode/**`
  or `.github/**` was touched by the coder.
- [x] **Rework history closed or named.** No prior `RW-HO-STRATA-016-*` exists;
  this audit opens `RW-HO-STRATA-016-1`.
- [x] **The support claim rests on the token gate (0/48), not on KL.** I concur
  with QAQC ruling #1 and adopt it: the gate is the end-to-end comparison the
  engine's own trajectory can fail, and it passed 48/48 against the Q4_K oracle
  with the f32 oracle agreeing 3/3. The KL is 4–5 orders inside its ceiling and
  is corroboration, not the argument.

### 2.1 The two extra workflow commits — **no contamination**

| Commit | What it is | Inside the reviewed range `8abcb3b..6adab78`? | Contaminates the review? |
|---|---|---|---|
| `632d246` | QAQC brief for handoff-only execution (DEC-051) + `STATUS.md` next action + handoff §14 | **No** (it is *after* `6adab78`) | **No** — workflow docs only; no Strata code, no evidence, no criterion. It is the artefact DEC-051 authorised, and it is the brief QAQC executed. |
| `e135559` | DEC-052 re-seats the five roles; touches `.opencode/agents/{architect,auditor,qaqc}.md`, `workflow/{DECISIONS,MODEL_POLICY,STATUS,USAGE_CHECKPOINTS}.md`, `workflow/model_policy.json`, `workflow/tools/usage_checkpoint.py` | **No** (it is *after* `6adab78`) | **No** — role/config only; it cannot change a token, a KL number, a hash or a verdict. |

Ruling: **both are outside the reviewed range and neither contaminates it.** The
branch HEAD (`717016d`) is 7 commits ahead of the pinned target `6adab78`; the
architect should merge/cite the pinned range, and note that the role seats were
re-cut at `e135559` *after* the bundle was assembled — which is why the bundle's
own provenance rows name the pre-DEC-052 seats. `check_model_policy.py --strict`
passes on the current HEAD, so the audit seat I am running on
(`opencode-go/minimax-m3.1-flash`) is the policy-conformant one.

The workflow diff `8abcb3b..6adab78` is **43 files, +3,143/−0** — all
additions, all inside `workflow/evidence/HO-STRATA-016/` plus the handoff, plus
`workflow/DECISIONS.md` (+71) and `workflow/STATUS.md` (+1) which come from the
**architect** commits `7c658dc` and `18ae0fc` (handoff + DEC-047/048), not from
the coder. The coder's own commits are `0cabd93`, `69fff7f`, `9cc12fe`,
`9e3e6e1`, `6adab78` — bundle scripts, captures, hashes, converged bundle
output, and the CODER_DONE state. ✔

---

## 3. Findings / rework

| # | Severity | Finding | Required action | Owner |
|---|---|---|---|---|
| **1** | **Major (FAIL)** | **AC-6's negative direction is proven with a binary that cannot fail.** The artifact offered for "in a build **without** the engine, the named refusal still fires — prove it" (§1.4 item 4; DEC-048) is `artifacts/flip.txt` → `build-hip/strata`. That binary was built **2026-11-15 18:49**, i.e. **before** `bac859ef9` (HO-STRATA-012, 2026-11-20) introduced `ModelFamily::DeepseekMoe`; `strings -a build-hip/strata \| grep -c "DeepSeek-MoE-16B-base"` = **0** (the family name is absent from the binary; `build-deepseek/strata` → 1). It therefore refuses the pack on the **PLE guard**, not on the **named family refusal**, and it cannot exhibit DEC-048 §3's failure mode at all (an unconditional `model_family_runs` header constant would leave its output byte-identical). The manifest nevertheless writes "`build-hip --native` → **named refusal**, exit 2", which the cited file does not contain. | **Rework — evidence only** (see `RW-HO-STRATA-016-1`): capture the negative direction from a build of the **reviewed tree `3c2f89555` without the deepseek engine**, and correct the manifest wording. No code change, no arithmetic change, no scope change. | Coder (`coder-primary`) |
| **2** | **Minor** | **QAQC ruling #3 overstates the evidence.** "The compile-time flip is honest … the `build-hip` refusal fires by name" is not supported: the refusal fires on `--ple-gguf`/`per_layer_token_embd.weight`, not by family name. QAQC's own Minor #1 saw the symptom on `--pack` but did not identify the deeper cause (the binary is from a pre-family-recognition lineage), so the vacuity went unflagged. | Covered by RW-1 item 1. The QAQC report is not to be edited by me; the architect may want a QAQC addendum if he prefers the PASS to stand unchanged. | Architect |
| **3** | **Minor** | **Unsourced number in the manifest.** `manifest.md` §5: "Host caveats: **47.0 GiB** device memory total". No artifact in the bundle contains that figure; every engine transcript reports `total=49359982592 bytes (45.970 GiB)`. AC-13 requires every numeric claim in the manifest to cite a command and a file containing it. | Correct to the engine's own report (45.970 GiB) or cite a command + capture that shows 47.0 GiB. (RW-1 item 2.) | Coder |
| **4** | **Note (no rework)** | **QAQC's 12.711 GiB vs the bundle's 23.821 GiB device memory — ruled NOT a defect.** The engine computes it as `used = total − free` from `cudaMemGetInfo` (`src/deepseek/ds_engine.cu:36-48`), i.e. a **device-wide** figure, not the engine's own footprint. `total` is identical in both sessions (45.970 GiB); `used` was 23.821 GiB in every 2026-11-27 capture and 12.711 GiB in every 2026-11-29 QAQC capture (stable *within* a session, different *across* sessions) — consistent with host/driver state on a unified-memory APU. Decisively, the **outputs are unaffected**: the QAQC's fresh logits dumps hash byte-identically to the stored ones. The value is incidental engine output and the manifest already says it is "reported by the engine, not claimed". **No rework.** | While editing the §5 sentence (item 3), state that the figure is host-state dependent. | Coder (cosmetic) |
| **5** | **Note (architect action)** | **QAQC report provenance.** The report was **transcribed by the architect** after the QAQC agent hit its 50-step cap; the raw outputs live in `/tmp/opencode/qaqc16/` — **outside the repo, and therefore rot-prone**. See §6 for my ruling on acceptability. | Copy the decision-relevant QAQC raw outputs into a repo-pinned location, or pin them by digest in `hashes-notes.txt`; record the transcription in `DECISIONS.md`. | Architect |
| **6** | **Note** | **The 12 external logits dumps (~78.6 MiB) are not in the bundle.** This is the handoff §5 size decision (A16-class), recorded in manifest §3 with digests + regeneration commands, and I verified all 12 digests on disk and reproduced the KL from them. **Compliant.** | None. | — |

### 3.1 Finding 1 — the exact evidence

**Cited artifact** (`workflow/evidence/HO-STRATA-016/artifacts/flip.txt`, lines 24-34):

```
=== build-hip --families ===
qwen4exp qwen35moe
exit: 0

=== build-hip --native <pack> --tokens P1 --max-new 16 (refusal expected) ===
strata generate: --native requires --ple-gguf (the PLE key is native too), and no shard of the model holds per_layer_token_embd.weight
exit: 2
```

**Cited claim** (`manifest.md` §2, AC-6 row): "`build-hip --native` → **named refusal**, exit 2".

**What is wrong, with commands (all run by me, 2026-11-29):**

```
$ ls -la build-hip/strata
-rwxrwxr-x … 39736088 2026-11-15 18:49 build-hip/strata          # built 12 days before the handoff

$ git log --oneline -S "DeepseekMoe" -- include/strata/artifact/model_family.hpp
59c83e2e8 HO-STRATA-016: …            # the S5 commit
bac859ef9 HO-STRATA-012: DeepSeek S1-S3 recognition, geometry, tensor inventory and --inspect   # 2026-11-20

$ git merge-base --is-ancestor bac859ef9 baf16363 ; echo $?
1                                   # NOT an ancestor -> the Nov-15 build cannot know the family

$ strings -a build-hip/strata       | grep -c "DeepSeek-MoE-16B-base"
0                                   # the family name is not in the binary
$ strings -a build-deepseek/strata  | grep -c "DeepSeek-MoE-16B-base"
1

$ ./build-hip/strata --native $PACK --tokens 549,6077,280,7239,317 --max-new 16
strata generate: --native requires --ple-gguf (the PLE key is native too), and no shard of the model holds per_layer_token_embd.weight
exit: 2                            # the PLE guard, not the family guard

$ ./build-hip/strata --pack $PACK --tokens 549,6077,280,7239,317 --max-new 16
strata generate: --ple-gguf is required; --no-ple explicitly enables a diagnostic ablation
exit: 2
```

**Vacuity, stated precisely.** DEC-048 §3 exists to catch "a header constant that
is true in every build [that] would make the SYCL/CUDA-only builds claim support
they lack". `build-hip/strata` contains neither the family enum nor the
constant, so under that failure mode its `--families` output and its refusal
would be **byte-identical**. The check cannot fail, therefore it proves nothing
about the S5 change. The positive half of the same criterion *is* genuinely
proven (the engine build lists `deepseek` and runs the pack), so AC-6 is
half-proven.

**The named refusal that must be shown** (from `include/strata/artifact/model_family.hpp:68-74`):

```
DeepSeek-MoE-16B-base (architecture 'deepseek') is recognised by Strata but this build does not run it yet
```

**Supporting checks I ran that show the behaviour is very likely correct — but
these are *not* a substitute for the bundle artifact:**

```
# scratch probe in /tmp (NOT in the repo), compiling the reviewed tree's header:
$ g++ -std=c++17 -I include            probe.cpp -o probe_no_engine
$ g++ -std=c++17 -I include -DSTRATA_HAVE_DEEPSEEK=1 probe.cpp -o probe_engine
$ ./probe_no_engine
model_family_runs(DeepseekMoe) = false
model_family_not_supported(DeepseekMoe) = "DeepSeek-MoE-16B-base (architecture 'deepseek') is recognised by Strata but this build does not run it yet"
$ ./probe_engine
model_family_runs(DeepseekMoe) = true
model_family_not_supported(DeepseekMoe) = ""
```

- `cmake/strata_gpu_engine.cmake:557` — `target_compile_definitions(strata PRIVATE
  STRATA_HAVE_DEEPSEEK=1)` sits **inside** the block that creates the
  `strata_deepseek` target; a build without the engine never defines the macro.
- `CMakeLists.txt:357` — `model_family_test` gets
  `$<$<TARGET_EXISTS:strata_deepseek>:STRATA_HAVE_DEEPSEEK=1>`, so a no-engine
  configuration compiles the **refusal** branch of the test.
- `src/program/generate.cpp:4854-4862` — the `--native` family refusal is in the
  **common** path (not `#if`-guarded), so a no-engine build of the reviewed tree
  reaches it and prints the named message.
- **Inherited, but *not cited* by this bundle:**
  `workflow/evidence/HO-STRATA-012/artifacts/native-deepseek-refusal.txt` and
  `workflow/evidence/HO-STRATA-014/artifacts/refusal.txt` both carry exactly the
  named refusal (from the pre-S5 tree, where the engine was compiled but the
  normal path still refused).

**Consequence for the support claim.** The claim itself is very likely true; it
is the *evidence* that is defective. The rework is therefore evidence-only and
must not touch the arithmetic, the prompts, the greedy rule, the reference pack
or the token count (the four fakery routes of §6).

---

## 4. Verdict

**FAIL** → **REWORK**. `workflow/handoffs/RW-HO-STRATA-016-1.md` is created and
names me (`auditor`) as the re-checker.

- The failed scope is **one criterion half**: the negative direction of **AC-6**
  (the support flip), plus the manifest wording items 2 and 3 above.
- **Everything else is verified PASS and is NOT in rework:** AC-1, AC-2, AC-3
  (0/48), AC-4 (KL, 4–5 orders inside the DEC-047 ceiling), AC-5, AC-7, AC-8,
  AC-9, AC-10, AC-11 (73/0), AC-12 (21/21), AC-13 — and the scope/guard-rail
  review of both `8abcb3b..6adab78` and `e2e7e1b..3c2f89555`.
- **The support claim's load-bearing evidence (the token gate) is sound** and is
  not affected by this FAIL. I concur with QAQC ruling #1: the support claim
  rests on the token gate (0/48), not on KL.
- After the rework is delivered, the handoff returns to **this reviewer**
  (auditor) for the re-check; the architect signs only after that.

---

## 5. Owner-task oversight (when applicable)

- Owner task: N/A — this audit is a handoff review, not an owner task.
- Checkpoints met: N/A.
- Owner acceptance: N/A.

---

## 6. Statement

I did not modify code, tests, docs, or configuration. The only artifacts I wrote
are this report and `workflow/handoffs/RW-HO-STRATA-016-1.md`. I did not touch
the handoff, `STATUS.md`, `DECISIONS.md`, the evidence bundle or the Strata
checkout (the Strata working tree is clean at `3c2f89555`; I only read it and
ran its existing binaries).

**On the QAQC report's provenance (asked of me explicitly).** The report was
prepared by the QAQC session `ses_dd771ac65ffeZIBW3qMDHxsZ4D` on
`opencode-go/glm-5.3-flash` and **transcribed by the architect** after the agent
hit its 50-step cap. My ruling: **acceptable as a disclosed deviation, with a
condition.** In its favour: the verdict and the three rulings are the QAQC
session's, not the architect's; model separation holds (QAQC `glm` vs coder
`qwen3.8`, R4 satisfied, confirmed by `check_model_policy.py --strict`); the
provenance is disclosed in the report itself, in handoff §15 and in the report's
§6 statement; and — decisively for the integrity of the *evidence* — I
independently re-derived every substantive result QAQC claimed: the token gate
from the committed transcripts, the KL byte-identically from the external dumps,
**all 12 of the QAQC's own fresh logits dumps hashing byte-identically to the
stored digests in `hashes-notes.txt`**, `check_bundle --strict` 73/0
byte-identical, `verdict_check.py` 21/21, the `build-hip` and `build-deepseek`
hashes, and the live `--families` output. The substance survives the
transcription. Against it: the architect is the final approver and transcribed
the QAQC's own report, which concentrates roles; there is no session transcript
in the repo to attest the transcription; the raw outputs sit in `/tmp`, outside
the repo, where they will rot; and a transcription step is exactly where QAQC
ruling #3's overstatement passed unchallenged — which is why this audit did not
rest on the report's word for anything. **Condition:** before signing, the
architect should (a) record the transcription and its reason in `DECISIONS.md`,
(b) move or digest-pin the decision-relevant QAQC raw outputs so the record
survives, and (c) note that the transcript is the record, not the transcription.

**Points the architect must decide before signing**

1. **Whether to accept inherited evidence instead of a fresh no-engine build**
   (RW-1 Option A vs Option B). Option A is cheap and closes the gap literally;
   Option B (citing HO-012/HO-014's refusal artifacts + the diff + the
   compile-probe argument) needs an explicit architect decision recorded in
   `DECISIONS.md`, because it is a relaxation of §1.4 item 4's "prove it".
   **My recommendation: Option A.** A support claim is the largest claim in the
   project so far and its honesty half should be a test that can fail.
2. **Whether the current `build-hip/strata` remains a valid "no-engine" host**
   for future S-series work. On gfx1150 the HIP build always compiles the deepseek
   engine (`cmake/strata_gpu_engine.cmake`), so the only no-engine binary on this
   host is a stale one. If S6/S7 need a no-engine build, the architect should
   decide now where it comes from (a CPU/no-GPU-engine configure into a fresh
   directory, `build-noengine/`) — `build-hip/` must not be rebuilt (guard rail).
3. **The QAQC transcription** — record it in `DECISIONS.md` and preserve the raw
   outputs (§6 above).
4. **The unsourced `47.0 GiB`** — correct or cite it (RW-1 item 2).
5. **Model seats.** DEC-052 re-cut the roles *after* the bundle was assembled, so
   the bundle's provenance rows name the pre-DEC-052 seats (QAQC on
   `opencode-go/glm-5.3-flash`, coder on `alibaba-token-plan/qwen3.8-flash`).
   That is consistent with R4 and needs no action, but the merge reference should
   be the pinned range `8abcb3b..6adab78` / `e2e7e1b..3c2f89555`, not the branch
   HEAD `717016d`.

**What I could not verify**

- I did **not** build the reviewed tree without the deepseek engine (a GPU-free
  configure of the whole Strata project is not a cheap auditor action), so the
  *runtime* named refusal in a no-engine build of `3c2f89555` is **not**
  demonstrated by me either. I verified the header logic by direct compilation
  (§3.1), the CMake gating by reading `cmake/strata_gpu_engine.cmake:557` and
  `CMakeLists.txt:357`, the `--native` refusal path by reading
  `src/program/generate.cpp:4854-4862`, and the prior-tree behaviour by the
  HO-012/HO-014 artifacts. That is source-and-precedent evidence, not the live
  artifact the handoff asks for — which is precisely the gap RW-1 closes.
- I did not re-run the full engine capture set myself (the QAQC's fresh runs and
  the coder's captures cover it, and I re-verified their digests, the token
  lines and the KL); I re-ran only the cheap, decisive parts.
- The 11.11 GiB device-memory delta between sessions is **attributed**, not
  root-caused (the `cudaMemGetInfo` total−free reading is device-wide; the
  identical logits dumps bound the effect to host state). It is not a claim, so
  no rework; but S6 owns perf and may want to pin it.
- I did not audit `workflow/handoffs/HO-STRATA-016-QAQC-BRIEF.md` against
  DEC-051 beyond noting it exists and is the brief QAQC executed.
