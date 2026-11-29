# RW-HO-STRATA-016-1 — rework request

| Field | Value |
|---|---|
| **Rework ID** | RW-HO-STRATA-016-1 |
| **Original handoff** | HO-STRATA-016 (DeepSeek S5 — exact token parity, KL, and the support claim) |
| **From → To** | Auditor (`auditor`, `opencode-go/minimax-m3.1-flash`) → Primary Coder (`coder-primary`) |
| **State** | REWORK |
| **Created (UTC)** | 2026-11-29T20:52Z |
| **Reviewer** | **Auditor** (`auditor` subagent) — the handoff returns to this reviewer for the re-check |
| **Audit report** | `workflow/reports/audit/HO-STRATA-016-audit.md` |
| **Pinned target** | workflow `wp/strata-016-deepseek-s5` @ `6adab78` (base `8abcb3b`) · Strata `strata-016-deepseek-s5` @ `3c2f89555` (base `e2e7e1b`) |
| **Nature of the rework** | **Evidence only.** No code change, no arithmetic change, no scope change. |

> **What is NOT in rework.** AC-1, AC-2, AC-3 (**0/48 token mismatches**), AC-4
> (KL 4–5 orders inside the DEC-047 ceiling), AC-5, AC-7, AC-8, AC-9, AC-10,
> AC-11 (73/0), AC-12 (21/21), AC-13, and the whole scope/guard-rail review of
> `8abcb3b..6adab78` and `e2e7e1b..3c2f89555` are **verified PASS by the
> auditor** and must not be re-litigated or altered. The token gate — the
> load-bearing evidence for the support claim — stands.

## 1. Failed criterion/criteria

| # | Criterion | Evidence (command + output/line) |
|---|---|---|
| **1** | **AC-6, negative direction** — "in a build **without** the engine, the named refusal still fires — **prove it**" (handoff §1.4 item 4; §4 AC-6 "`--families` lists `deepseek` **with** the engine and **not without**; the refusal fires without the engine"; DEC-048 §2/§3 and its *Consequences*: "a build without it refuses by name … The AC set must prove both, not just the happy path"). | **The cited artifact does not show the named refusal.** `workflow/evidence/HO-STRATA-016/artifacts/flip.txt` (lines 24-34):<br>`=== build-hip --families ===`<br>`qwen4exp qwen35moe`<br>`exit: 0`<br>`=== build-hip --native <pack> --tokens P1 --max-new 16 (refusal expected) ===`<br>`strata generate: --native requires --ple-gguf (the PLE key is native too), and no shard of the model holds per_layer_token_embd.weight`<br>`exit: 2`<br>— that is the **PLE guard**, not the named family refusal (`DeepSeek-MoE-16B-base (architecture 'deepseek') is recognised by Strata but this build does not run it yet`).<br><br>**And the binary cannot fail.** Auditor runs, 2026-11-29:<br>`ls -la build-hip/strata` → mtime **2026-11-15 18:49** (12 days before the handoff);<br>`git log --oneline -S "DeepseekMoe" -- include/strata/artifact/model_family.hpp` → `bac859ef9` (HO-STRATA-012, **2026-11-20**);<br>`git merge-base --is-ancestor bac859ef9 baf16363` → **false** (the Nov-15 build cannot know the family);<br>`strings -a build-hip/strata \| grep -c "DeepSeek-MoE-16B-base"` → **0** (present in `build-deepseek/strata` → 1);<br>`./build-hip/strata --pack $PACK --tokens 549,6077,280,7239,317 --max-new 16` → `strata generate: --ple-gguf is required; --no-ple explicitly enables a diagnostic ablation`, exit 2.<br>→ Under DEC-048 §3's failure mode (an unconditional `model_family_runs` header constant) this binary's output would be **byte-identical**. The check is vacuous. |
| **2** | **AC-13 / §8 evidence rule** — "every numeric claim in the manifest cites a command and a file that contains it". | `workflow/evidence/HO-STRATA-016/manifest.md` §5: "Host caveats: **47.0 GiB** device memory total; engine load + buffers measured 23.821 GiB used (`artifacts/flip.txt`)". No artifact in the bundle contains `47.0`; every engine transcript reports `total=49359982592 bytes (**45.970 GiB**)` (e.g. `artifacts/flip.txt:18`, `artifacts/runs/engine_p1_tokens.txt:13`, `test-output.txt:158`). `47.0 GiB` has no command and no file behind it. |
| **3** | **Manifest wording / AC-6 row** — the manifest must describe what the artifact shows. | `manifest.md` §2 AC-6 row: "`build-hip --native` → **named refusal**, exit 2". The cited file shows a PLE-guard refusal. The wording overstates the artifact (this is the same defect as row 1 seen from the manifest side). While §5 is being corrected, please also record that the device-memory *used* figure is host-state dependent: **23.821 GiB** in every 2026-11-27 capture, **12.711 GiB** in every 2026-11-29 QAQC capture, same binary `8b84f55a…`, identical `total` 45.970 GiB, byte-identical logits dumps; the engine computes it as `total − free` from `cudaMemGetInfo` (`src/deepseek/ds_engine.cu:36-48`), i.e. a device-wide reading, not the engine's own footprint. It is incidental output and is **not** a claim — this item is documentation only. |

### 1.1 Supporting facts the coder must not have to re-derive

- The **behaviour is very likely already correct**; the audit verified it by
  reading and by a scratch compile, not by the bundle:
  - `cmake/strata_gpu_engine.cmake:557` defines `STRATA_HAVE_DEEPSEEK=1` for
    `strata` **only inside** the block that creates the `strata_deepseek` target;
  - `CMakeLists.txt:357` gives `model_family_test` the macro only if
    `strata_deepseek` exists, so a no-engine configuration compiles the
    **refusal** branch of that test;
  - `src/program/generate.cpp:4854-4862` — the `--native` family refusal is in the
    **common** path, not `#if`-guarded, so a no-engine build of the reviewed tree
    reaches it;
  - the reviewed tree's header, compiled with and without
    `-DSTRATA_HAVE_DEEPSEEK=1` (auditor scratch probe in `/tmp`, not in the
    repo), gives `model_family_runs(DeepseekMoe) = false` and
    `model_family_not_supported(DeepseekMoe) = "DeepSeek-MoE-16B-base
    (architecture 'deepseek') is recognised by Strata but this build does not run
    it yet"` without the macro, `true` / `""` with it;
  - the named refusal **already exists in signed prior evidence** —
    `workflow/evidence/HO-STRATA-012/artifacts/native-deepseek-refusal.txt` and
    `workflow/evidence/HO-STRATA-014/artifacts/refusal.txt` — but this bundle
    does not cite it.

## 2. Required fix

**Option A (preferred — satisfies AC-6 literally).** Produce the negative
direction from a build of the **reviewed tree `3c2f89555` that does not compile
the deepseek engine**, and put the captures in the bundle:

1. Configure/build the reviewed tree in a **new** directory (e.g.
   `build-noengine/`) in a configuration where the `strata_deepseek` target does
   **not** exist — on gfx1150 the HIP build always compiles the engine
   (`cmake/strata_gpu_engine.cmake`), so a GPU-engine-free configure is needed.
   **Do not rebuild `build-hip/`** (guard rail) and do not touch the existing
   `build-hip/` or `build-deepseek/` trees.
2. Capture, with raw output and exit codes:
   - `<no-engine>/strata --families` → must **not** list `deepseek`;
   - `<no-engine>/strata --native $PACK --tokens 549,6077,280,7239,317 --max-new 16`
     → must print the **named family refusal**
     (`DeepSeek-MoE-16B-base (architecture 'deepseek') is recognised by Strata
     but this build does not run it yet`) and exit **2**;
   - `<no-engine>/model_family_test` → must print
     `the engine guard refuses DeepSeek: recognised, not supported yet … ok`
     and `ALL PASSED`, exit 0.
3. Store them as `workflow/evidence/HO-STRATA-016/artifacts/flip-no-engine.txt`
   (plus the no-engine binary's SHA-256 and the configure/build command line),
   and update `commands.log`, `manifest.md` (AC-6 row), `test-output.txt`,
   `hashes.txt` / `hashes-notes.txt` accordingly.
4. If a no-engine `strata` binary cannot be produced on this host, say so
   explicitly in the manifest and fall back to **Option B**.

**Option B (only with an architect decision).** If the architect decides, in
`DECISIONS.md`, to accept inherited evidence instead of a fresh no-engine build,
then: (a) cite `workflow/evidence/HO-STRATA-012/artifacts/native-deepseek-refusal.txt`
and `workflow/evidence/HO-STRATA-014/artifacts/refusal.txt` by path **and**
digest in the manifest; (b) still run the **no-engine `model_family_test`**
(item 2.3 above) — that is cheap and directly exercises the refusal branch;
(c) state in the manifest that the negative direction rests on inherited +
diff + unit-test evidence rather than on a live no-engine `strata` run; and
(d) fix rows 2 and 3 below. **Option B requires the architect's recorded
decision before the architect signs** — it is a relaxation of §1.4 item 4's
"prove it" and is the architect's call, not the coder's.

**Also required (all options):**

5. **Correct the manifest's AC-6 row** so it no longer describes the PLE-guard
   message as the "named refusal". Name, per sub-claim, which artifact proves
   which part (`--families` without `deepseek`; the refusal; the named family
   refusal).
6. **Correct or source `47.0 GiB`** in manifest §5 (row 2 above).
7. **Record the device-memory variance** in the same §5 sentence (row 3 above) so
   a later reader does not treat `23.821 GiB` as a stable measurement.

**Files / areas allowed to change**

- `workflow/evidence/HO-STRATA-016/**` — `manifest.md`, `commands.log`,
  `test-output.txt`, `hashes.txt`, `hashes-notes.txt`, and **new** artifacts
  (e.g. `artifacts/flip-no-engine.txt`).
- The **workflow** branch `wp/strata-016-deepseek-s5` only (new commits on top
  of `6adab78`).
- A **new** Strata build directory (e.g. `build-noengine/`) — build output only,
  not committed.
- **Nothing else.** No change to the Strata source at `3c2f89555`, no change to
  the prompts, the greedy rule, the reference pack, the token count, the KL
  ceiling, the token gate, or any prior bundle. `DECISIONS.md`, `STATUS.md` and
  the handoff are the architect's/auditor's to write — **not** the coder's.

## 3. Evidence required to prove the fix

- `artifacts/flip-no-engine.txt`: the three captured outputs (no-engine
  `--families`, no-engine `--native` refusal, no-engine `model_family_test`)
  with cwd, env and exit codes, plus the no-engine binary's `sha256sum` and the
  exact configure/build commands.
- The manifest's AC-6 row must cite that file for the negative direction, and
  must not call the PLE-guard message a named refusal.
- `commands.log` gains the configure/build/capture commands with exit codes.
- `hashes.txt` / `hashes-notes.txt` updated for every new/changed bundle file
  (immutable files only; pin mutable inputs by commit).
- `test-output.txt` rebuilt after the final capture (DEC-041 §2 capture
  ordering: capture to `/tmp`, then move; `;` never `&&`).
- `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-016 --strict`
  → `RESULT: PASS (73 checks, 0 warnings)` — **or the new count**, and
  `artifacts/check_bundle.txt` must be the fixed-point output of a fresh
  `--strict` run on the committed tree (`cmp` exit 0 against the stored file).
- `python3 workflow/evidence/HO-STRATA-016/scripts/verdict_check.py` →
  `RESULT: PASS`, with the verdict-consistency coverage extended to the new
  artifact (it must stay at "every PASS-cited artifact claim covered").
- Re-run the **full** acceptance set, not only the fixed item — at minimum the
  token gate (0/48) and the KL summary must still reproduce byte-identically,
  and `build-hip/strata` must still hash to
  `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858`.

## 4. Guard rails

- **Fix only the failed criterion; no unrelated changes.** The token gate, the
  KL, the arithmetic, the prompts, the greedy rule, the reference pack and the
  token count are **not** in scope (handoff §6: "the four ways this gate could
  be faked" — changing the prompt tokens, the greedy rule, the reference pack or
  the token count is **not permitted**).
- **Do not rebuild `build-hip/`** (`d58ee239…`) and do not modify the existing
  `build-hip/` or `build-deepseek/` trees; build the no-engine configuration in
  a **new** directory.
- **Do not change the Strata source** at `3c2f89555`; if the no-engine build
  needs a source change, **stop and raise a deviation** (do not patch).
- Do not touch `src/core/**`, `src/qwen35/**`, the tokenizer, any merged
  `workflow/evidence/HO-STRATA-0xx/` bundle, `DECISIONS.md`, `STATUS.md`,
  `.opencode/**`, `.github/**`, or `workflow/handoffs/HO-STRATA-016.md`.
- No new dependency without approval. No secrets in the bundle, the logs or the
  handoff.
- Re-run the **full** acceptance set, not only the failed item, and update
  `workflow/evidence/HO-STRATA-016/` with the new run.
- If the no-engine capture cannot be produced on this host, **report that as
  BLOCKED with the exact error** and propose Option B — do not silently substitute
  the stale `build-hip/strata` again.

## 5. Acknowledgment

| Role | Date | Note |
|---|---|---|
| Coder | 2026-11-29 | Option A packaged: `artifacts/rerun-acceptance.txt` moved in and its generators committed (`scripts/rw1-rerun.sh`, `scripts/rw1-gate.py`, byte-identical); `verdict_check.py` extended 21 → **34 checks, 34/34 PASS** (one predicate re-scoped to the command's own stdout block — tightened, not weakened); `test-output.txt` rebuilt after the final capture (DEC-041 §2); `hashes.txt` regenerated (49 files, `sha256sum -c` all OK); AC-11 converged at **PASS (86 checks, 0 warnings)** with a fresh `--strict` run on the committed tree `cmp`-identical to the stored file. Evidence only — no code, arithmetic, scope or token-gate change; `build-hip/` and `build-deepseek/` untouched (`d58ee239…`, `8b84f55a…` re-read). Content commit `5c450b2`, then the fixed-point commit. |
| Auditor (re-check) | 2026-11-29 | **PASS — RW-1 CLOSED.** The three failed items are delivered and independently verified. (1) AC-6's negative direction is proven by a **live no-engine build of the reviewed tree `3c2f89555`**: `--families` → `qwen4exp` (**no `deepseek`**), exit 0; `--native <pack>` → the **named** family refusal `DeepSeek-MoE-16B-base (architecture 'deepseek') is recognised by Strata but this build does not run it yet`, exit **2**; `model_family_test` → `the engine guard refuses DeepSeek: recognised, not supported yet … ok`, `ALL PASSED`, exit 0. I **re-ran all three myself** on the recorded binary digests (`27d8b3a7…`, `46ccce95…`) and got identical outputs and exit codes. Build-system proof: `make help \| grep -c strata_deepseek` → 0, `flags.make` → 0 `STRATA_HAVE_DEEPSEEK` for `strata` and `model_family_test`, and the binary **does** carry the family name (`strings` → 1) unlike the stale `build-hip` binary (→ 0) I rejected. **The check can now fail** — under DEC-048 §3's failure mode this build would print `deepseek` and the test would fail — which is precisely what the stale binary could not do. (2) The unsourced `47.0 GiB` is removed; §5 now carries the sourced **45.970 GiB** (`total=49359982592 bytes`, as printed by the engine in every transcript). (3) The device-memory variance is recorded as host-state dependent and incidental, and the AC-6 row names per sub-claim which artifact proves what, with `artifacts/flip.txt` kept as provenance and explicitly labelled *not* the negative direction. **Both reserved judgements upheld:** the `-DCMAKE_CXX_FLAGS` aliases are **acceptable** (no repo file changed; they rename two CUDA stream symbols to their HIP equivalents in an unrelated library TU; the refusal is header-inline and exits before any stream creation; `--families` and `model_family_test` involve no GPU code at all; the stock gfx906 build **failure** is disclosed verbatim); `HIP_VISIBLE_DEVICES=""` **does not weaken** the claim (it is the device guard's own prescribed remedy; the guard it bypasses is an unrelated hardware guard; the refusal is a compile-time decision, and two of the three captures need no device). Bundle re-verified by me on the committed tree: `check_bundle --strict` **87/0** with the fixed point (`cmp` 0), `verdict_check.py` **34/34 PASS**, `hashes.txt` **50/50 OK** and complete, the committed assembler reproduces `test-output.txt` byte-identically and idempotently **from git, not from `/tmp`**, and the full acceptance re-run holds the token gate at **0/48** with the KL tables and all twelve dumps byte-identical and `build-hip/strata` still `d58ee239…`. **No blocking finding.** Four non-blocking items (R-1 stale `86`→`87` in the manifest; R-2 stale handoff counts; R-3 DEC-053's QAQC-raw-outputs preservation still open; R-4 the gfx906 configuration also lacks `STRATA_HAVE_QWEN35`) are carried in `workflow/reports/audit/HO-STRATA-016-audit.md` §7.4–§7.5 for the architect's sign-off. Transition: `AUDIT_REVIEW` → **`ARCHITECT_APPROVAL`** (`AUDITOR_TO_ARCHITECT`). |

**Escalation:** a second failure on the same criterion goes to the architect.
**Not needed — the re-check is a PASS; RW-1 is closed.**
