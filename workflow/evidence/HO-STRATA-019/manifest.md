# Evidence manifest — HO-STRATA-019

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-019 — DeepSeek context fit guard (the OOB bug S6 found) |
| **Commit / branch (Strata)** | `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3` on `strata-019-ds-fit-guard`, cut from `strata-016-deepseek-s5` @ `3c2f89555ad5723e4ecfa8e1995fc8921d93b556`; diff **1 file, +21 / −0** (`src/deepseek/ds_engine.cu` only) |
| **Commit / branch (workflow)** | `wp/strata-019-ds-fit-guard` (base `main` @ `76e734e`); acceptance `3442133`; capture `c055ff87` (pins: `hashes-notes.txt` §Commit pins) |
| **Author / date (UTC)** | Primary Coder (`coder-primary`) / 2026-11-30 → 2026-12-01 |
| **Environment** | Linux 7.0.0-42-generic · AMD gfx1150 (Radeon 890M iGPU, Ryzen AI 9 HX 370) · ROCm 10.1 (`/opt/rocm/core-10.1`, HIP 7.16.26385, clang 24.0.0git) · cmake 3.28.3 · gcc 13.3.0 · Python 3.14.10 · 24 cores |
| **Working directory** | `/home/kupipi/Documents/git/strata` for engine/oracle commands; `/home/kupipi/Documents/git/gfx1150-inference` for bundle commands |

## 0. What the fix is

In `src/deepseek/ds_engine.cu`, after the `--tokens is required` validation
and **before** rope setup, `load_model()` and `alloc_buffers()`:

```cpp
const int64_t ctx = std::min<int64_t>(o.max_context, 4096);
if (o.max_new > ctx || (int64_t)o.tokens.size() > ctx - o.max_new) { /* named stderr refusal */ return 2; }
```

The refusal text (verbatim in every `artifacts/guard/refuse_*.txt`):

> `strata-deepseek: context fit guard: prompt <N> tokens + --max-new <M> do not fit the effective context window of <ctx> tokens; the engine caps --max-context at 4096 (the KV cache size). Remedy: shorten the prompt (--tokens) or reduce --max-new.`

It names the prompt length, `--max-new`, the 4096 cap, and the remedy, and
exits 2 before any model load or allocation. The 4096 clamp itself is
unchanged; no arithmetic, prompt, greedy, pack or token-count change.

## 1. Commands

`commands.log` holds the full copy-paste list (cwd, env, exit codes; DEC-041
§2: captures to `/tmp` then copy, `;` never `&&`). Key commands:

| # | Command (copy-paste) | CWD | Exit | Output file |
|---|---|---|---|---|
| 1 | `cmake --build build-deepseek --target strata model_family_test gguf_geometry_test -j$(nproc)` | Strata | 0 | `artifacts/ac1-build.txt` |
| 2 | `sha256sum build-hip/strata build-deepseek/strata … src/deepseek/ds_engine.cu` (pre- and post-change) | Strata | 0 | `artifacts/env.txt`, `artifacts/ac1-build.txt` |
| 3 | `bash workflow/evidence/HO-STRATA-019/scripts/test_fit_guard.sh` (internally: `gen_tokens.py` 4096/4095/5000 → `./build-deepseek/strata --native $PACK --tokens $T --max-new … --max-context …`) | gfx1150-inference | 0 | `artifacts/fit-guard-summary.txt`, `artifacts/guard/*.txt` |
| 4 | `bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` (oracle ×3, engine ×3, Qwen ×2 builds, both tests, `build-hip` re-hash) — **RW-1**: script fixed in `de80dfa` to resolve `SCRIPT_DIR` before its `cd`; re-run twice, relative from the workflow repo and absolute from `/tmp`, both exit 0 (commands.log §RW-1) | caller cwd (script `cd`s to Strata) | 0 | `artifacts/regress-summary.txt`, `artifacts/runs/*` |
| 5 | `python3 workflow/evidence/HO-STRATA-019/scripts/gate_check.py /tmp/opencode/HO-STRATA-019/runs` | gfx1150-inference | 0 | `artifacts/token-gate.txt` |
| 6 | `git format-patch 3c2f89555..HEAD` → `patches/0005-ds-fit-guard.patch` | Strata | 0 | `patches/0005-ds-fit-guard.patch` |
| 7 | worktree `baf16363` + `git apply` 0001…0004 + `git apply --check` 0005 + tree-hash identity | apply-check worktree | all 0 | `patches/apply-check.txt` |
| 8 | `git diff --stat 3c2f89555 HEAD` · `git diff --stat baf16363 HEAD` | Strata | 0 | `artifacts/ac7-stats.txt` |
| 9 | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-019 --strict` | gfx1150-inference | 0 | `artifacts/check_bundle.txt` |

## 2. Acceptance criteria ↔ evidence

| # | Criterion | Command / check | Observed | Pass? |
|---|---|---|---|---|
| **AC-1** | Builds; patch applies | cmds 1, 7 | build exit 0; `git apply --check 0005` exit 0 on `baf16363`+`0001…0004`; **tree identity exact** vs `3c2f89555` (`515815d5…`) so the check ran on the byte-for-byte base | PASS |
| **AC-2** | The guard fires | cmd 3 | `4096+1` (108 ms), `4095+2` (104 ms), `5000+1` (105 ms, `--max-context 5000` → window 4096): each exit **2**, the named message, **no `after model load` line**, < 5 000 ms. Beyond-spec 4th case `5+5000` (102 ms) covers the `max_new > ctx` branch. Raw transcripts `artifacts/guard/` | PASS |
| **AC-3** | Positive control | cmd 3 | `5 + 64`: exit 0, **64 ids**, first 16 `8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280` = S5 P1; the `after model load` line IS present (load path exercised) | PASS |
| **AC-4** | Token gate unchanged | cmds 4–5 | **0 / 48** mismatches (engine vs Q4_K oracle, P1/P2/P3 × 16); fresh engine AND oracle lines identical to the stored HO-016 artifacts 3/3; P1 == HO-010 run1.txt | PASS |
| **AC-5** | Qwen regression unchanged | cmd 4 | 32 ids on `build-deepseek`: `diff` vs HO-007 `generated-token-ids.txt` exit **0**; `build-hip` run cmp-identical; `build-hip/strata` re-hashed after ALL runs = `d58ee239…` (never rebuilt) | PASS |
| **AC-6** | Tests | cmd 4 | `model_family_test` ALL PASSED exit 0; `gguf_geometry_test` all passed exit 0 | PASS |
| **AC-7** | Patch measured | cmd 6, 8 | `3c2f89555..HEAD`: `src/deepseek/ds_engine.cu` +21/−0 only (plus bundle scripts, which are workflow-repo files, not Strata). Cumulative `baf16363..HEAD`: 15 files, **+1,803 / −33** (HO-016's +1,782/−33 through 0004, plus this +21) | PASS |
| **AC-8** | Evidence gate | cmd 9 | `check_bundle … --strict` — **PASS (71 checks, 0 warnings)**, exit 0 (68 through CODER_DONE; **+3** B2 lines after RW-1 added the three raw re-run captures), verdict in the tail of `artifacts/check_bundle.txt`; FIXED POINT proven by `cmp` exit 0 of a fresh run against the committed artifact (iterations in commands.log §AC-8 and §RW-1: 67 → 68 → stable → 71 → stable) | PASS |
| **AC-9** | No unrelated change; no claim | diff review, §0/§4 below | one file, the guard; no perf/quality claim anywhere; timings are guard-path wall-clock only, single profile named | PASS |

## 3. Artifacts and hashes

All bundle files are listed with full SHA-256 in `hashes.txt` (repo-relative,
plus the HO-010/HO-016/HO-007 reference files used by AC-4/AC-5). External and
machine-local digests, commit pins, generator-argv digests and the patch-series
note are in `hashes-notes.txt`. Key inputs:

| Artifact | Path | SHA256 |
|---|---|---|
| Q4_K_M pack | `~/.cache/huggingface/hub/…/deepseek-moe-16b-base-q4_k_m.gguf` | `f00ecd83…` (= handoff §3; full in `hashes-notes.txt`) |
| Engine binary (pre-fix) | `build-deepseek/strata` | `8b84f55a…` (matches §3 of the handoff) |
| Engine binary (post-fix) | `build-deepseek/strata` | `3a763ad6…` |
| Signed binary (untouched) | `build-hip/strata` | `d58ee239…` (before and after all runs) |
| ds_engine.cu before / after | strata `3c2f89555` / `20bd0c5b1` | `9f49e0b2…` / `58a7aab6…` |

## 4. Failures, skips, limits

- **No AC failed.** The first apply-check pass recorded a misleading
  `git diff --stat 3c2f89555` sanity line (7 files "deleted") because
  `git apply` without `--index` leaves the worktree's new files untracked in
  that worktree's stale index; the check was **redone** with staged
  tree-hash comparison and the mechanism is explained in
  `patches/apply-check.txt`. The contractual `git apply --check` result
  (exit 0) was correct in both passes.
- **Boundary accept** (`n_prompt + max_new` exactly = ctx) was not run:
  a 4095-token prefill costs minutes and exercises the allocation path, not
  the guard; acceptance semantics are proven by the positive control and by
  the guard's inequality. **No boundary-refusal gap:** `4095+2` is the
  smallest refused configuration above the boundary (`4095+1` fits).
- The optional `--max-context` clamp notice (§1) was **not added**: the
  refusal already names the 4096 cap; the handoff says "do not add noise
  otherwise".
- `build-hip/` was not rebuilt (rail); `build-deepseek` rebuilt once
  (hash change `8b84f55a…` → `3a763ad6…` expected per handoff §3).
- **RW-HO-STRATA-019-1 (QAQC FAIL, evidence reproducibility only).** The
  driver `scripts/gate_regress.sh` resolved `gate_check.py` **after** its
  `cd "$STRATA"`, so the relative invocation recorded in `commands.log`
  failed when QAQC ran it verbatim (script exit 1; raw QAQC capture
  `/tmp/opencode/qaqc019-regress.txt`) — the stored artifacts came from an
  absolute-path invocation, breaking command↔run agreement. Fixed by
  resolving `SCRIPT_DIR` from `BASH_SOURCE` before any `cd` (commit
  `de80dfa`; same one-line hardening applied to `test_fit_guard.sh` for its
  `GEN` path — F-2, preventive). The driver was then re-run **twice** with
  the fixed script, relative-from-the-repo and absolute-from-`/tmp`, and
  `regress-summary.txt`/`token-gate.txt`/`hashes.txt` refreshed from those
  runs (commands.log §RW-1). No AC substance changed: the guard, the Strata
  commits, the binaries and every AC-1…AC-9 measurement stand as first
  recorded; QAQC independently reproduced them all (§1 of the RW).
- One profile for every claim: gfx1150 · deepseek-moe-16b-base Q4_K_M
  `f00ecd83…` · engine `3a763ad6…` · prompts P1/P2/P3 (gate) and the
  `gen_tokens.py` cycle pattern (refusals). No performance or quality claim.

## 5. Environment notes

- Engine runs: `LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib`; oracle runs:
  `LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin` (llama.cpp pin
  `78e05298`, oracle `a9575ffd…` = HO-016 pin).
- The `strata` binary dispatches DeepSeek GGUFs to the engine path after
  reading **only the GGUF header** (`src/program/generate.cpp:3711`) — the
  ≤ 108 ms refusals are possible because nothing is loaded.
- Host: single user workstation; `/tmp/opencode/HO-STRATA-019/` staging is
  build output, not repo state.

## 6. Statement

- [x] Commands are reproducible.
- [x] Outputs are raw; no paraphrasing.
- [x] No secrets.
- [x] Every claim cites a command in `commands.log` and a file in this bundle.
- [x] One profile per claim (hardware, model, quant, workload named in §4).
