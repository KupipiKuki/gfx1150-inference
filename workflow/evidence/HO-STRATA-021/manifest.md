# Evidence manifest — HO-STRATA-021

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-021 — Attention score buffer overflow (`n_kv > 256`), P0 |
| **Commit / branch (Strata)** | `23b4ba47be156f84a5edbc0f0411f37ea53cc58b` on `strata-021-attn-scores`, cut from `strata-019-ds-fit-guard` @ `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3`; diff **3 files, +74 / −14** (all under `src/deepseek/**`): `ds_kernels.cu` (kernel), `ds_kernels.cuh` (comment), `ds_engine.cu` (launch line + comment) |
| **Commit / branch (workflow)** | `wp/strata-021-attn-scores` (base `main` @ `f02fe95`); handoff `4c021cc45adf…`; acceptance+scaffold `060517b`; captures `18021f5a13c1…`; capture-commit (final handoff record + bundle) pinned in `hashes-notes.txt` §Commit pins |
| **Author / date (UTC)** | Primary Coder (`coder-primary`, `alibaba-token-plan/qwen3.8-flash`) / 2026-12-04 |
| **Environment** | Linux 7.0.0-42-generic · AMD gfx1150 (Radeon 890M iGPU, Ryzen AI 9 HX 370) · ROCm 10.1 (`/opt/rocm/core-10.1`, HIP 7.16.26385, clang 24.0.0git) · cmake 3.28.3 · gcc 13.3.0 · Python 3.14.10 · 24 cores |
| **Working directory** | `/home/kupipi/Documents/git/strata` for engine/oracle commands; `/home/kupipi/Documents/git/gfx1150-inference` for bundle commands |

## 0. The defect and the fix

`src/deepseek/ds_kernels.cu` (pre-fix, blob `c4339e6a…`) declared a fixed
local `float scores[256]` (line 37) and wrote `scores[p]` for every
`p < n_kv` (`:45`, `:51`, `:57`, `:66`); `n_kv = pos + 1` reaches the
4096-context clamp (`ds_engine.cu`), so every attention call past 256
positions wrote and read **out of bounds** — undefined behaviour.

**Fix — design (A), block-per-head + dynamic shared memory, with
arithmetic-order discipline** (§11 log of the handoff):

- grid = `n_head` blocks (16), block = 256 threads, dynamic shared =
  `4 * n_kv` bytes (≤ 16 KB at 4096 — under the 48 KB default limit, no
  attribute opt-in). The per-position buffer is exactly `n_kv` floats.
- Every **order-sensitive** step keeps the original scalar IEEE order:
  per-score FMA chain over `d` (P1), exp+sum sequential in `p` (P2,
  thread 0), per-`d` weighted accumulation over `p` (P4); only
  order-free work is parallel (positions in P1/P3, dims in P4, the
  set-based `fmaxf`). **Consequence: for every n_kv where the old
  kernel was defined (≤ 256), the new kernel is bit-identical per
  value** — the token gate is a re-confirmation, not the only defense.
- `ds_engine.cu`: only the `k_mha_decode<<<…>>>` line + comment changed;
  `ds_kernels.cuh`: comment only; signature unchanged.

## 1. Commands

`commands.log` holds the full copy-paste list (cwd, env, exit codes;
DEC-041 §2: captures to `/tmp/opencode/HO-STRATA-021` then copy, `;` never
`&&`). Key commands:

| # | Command (copy-paste) | CWD | Exit | Output file |
|---|---|---|---|---|
| 1 | `bash scripts/run_oracle_p512.sh` → `LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin /tmp/opencode/oracle_s5 --model $PACK --tokens $(cat …/prompt_512.tokens) --n 1` | Strata | 0 | `artifacts/runs/oracle_p512.txt{,.meta}` |
| 2 | `cmake --build build-deepseek --target strata model_family_test gguf_geometry_test -j$(nproc)` | Strata | 0 | `artifacts/ac1-build.txt` |
| 3 | `grep -rn 'scores\[256\]' src/deepseek/` (post-fix) + buffer/launch excerpt | Strata | 1 / 0 | `artifacts/ac2-buffer.txt` |
| 4 | `bash scripts/run_engine_p512.sh r1; bash scripts/run_engine_p512.sh r2` → `LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib ./build-deepseek/strata --native $PACK --tokens $(cat …/prompt_512.tokens) --max-new 1` | Strata | 0 | `artifacts/runs/engine_p512_r{1,2}.txt{,.meta}` |
| 5 | `bash scripts/parity_check.sh` | gfx1150-inference | 0 | `artifacts/parity-512.txt` |
| 6 | `bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` (oracle ×3, engine ×3 @ 16, Qwen ×2 builds, `model_family_test`, `gguf_geometry_test`, `build-hip` re-hash; reuses the RW-1-fixed HO-019 driver **unchanged**, default `OUT=/tmp/opencode/HO-STRATA-019` staging — committed HO-019 bundle untouched) | caller cwd (script `cd`s to Strata) | 0 | `artifacts/regress-summary.txt`, `artifacts/runs/*` |
| 7 | `python3 workflow/evidence/HO-STRATA-019/scripts/gate_check.py /tmp/opencode/HO-STRATA-021/runs` | gfx1150-inference | 0 | `artifacts/token-gate.txt` |
| 8 | `git format-patch 20bd0c5b1..HEAD` → `patches/0006-attn-scores.patch` | Strata | 0 | `patches/0006-attn-scores.patch` |
| 9 | `bash scripts/apply_check.sh` (worktree `baf16363` + `git apply` 0001…0005 + tree identity vs `20bd0c5b1` + `git apply --check 0006` + apply + tree identity vs `23b4ba47b`) | gfx1150-inference | 0 | `patches/apply-check.txt` |
| 10 | `git diff --stat 20bd0c5b1 HEAD` · `git diff --stat baf16363 HEAD` | Strata | 0 | `artifacts/ac7-stats.txt` |
| 11 | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-021 --strict` | gfx1150-inference | 0 | `artifacts/check_bundle.txt` |

## 2. Acceptance criteria ↔ evidence

| # | Criterion | Command / check | Observed | Pass? |
|---|---|---|---|---|
| **AC-1** | Builds; patch applies | cmds 2, 9 | build exit 0 (one pre-existing warning, `ds_engine.cu:780 unused 'teacher_mode'`, region untouched); `git apply --check 0006` exit 0 on `baf16363`+`0001…0005` with **tree identity exact** vs `20bd0c5b1` (`c0ba8f64…`), and the full series tree == `23b4ba47b` tree (`dccf5b01…`) | PASS |
| **AC-2** | No fixed 256 buffer | cmd 3 | `grep "scores[256]"` exit **1** (absent, comments included); buffer = `extern __shared__ float scores[]` (`ds_kernels.cu:55`) sized `4*n_kv` at launch (`ds_engine.cu:398`); safety chain `n_kv ≤ pos+1 ≤ max_context ≤ 4096` cited line-by-line (clamp `:734`, KV alloc `:319-320`, loop `:984`) | PASS |
| **AC-3** | 512-token correctness | cmds 1, 4, 5 | oracle `gen: 280`; engine r1 `gen: 280` — **identical token**; both runs completed exit 0, no corruption/abort; the 512 prompt puts `n_kv` at 257…512 for the final positions, beyond the old array | PASS |
| **AC-4** | Token gate unchanged | cmds 6, 7 | **0 / 48** mismatches; fresh engine AND oracle lines identical to the stored HO-016 artifacts 3/3; P1 == HO-010 run1.txt; == signed S5 references | PASS |
| **AC-5** | Qwen regression | cmd 6 | 32 ids on `build-deepseek`: `diff` vs HO-007 `generated-token-ids.txt` exit **0**; `build-hip` run cmp-identical; `build-hip/strata` re-hashed after ALL runs = `d58ee239…` (never rebuilt) | PASS |
| **AC-6** | Determinism | cmds 4, 5 | engine 512 r1 == r2 (identical token, identical full transcripts — cmp); (16-token lines also reproduce the signed refs under cmd 7) | PASS |
| **AC-7** | Patch measured | cmds 8, 10 | per-base `20bd0c5b1..HEAD`: 3 files in `src/deepseek/**` only, **+74/−14**; cumulative `baf16363..HEAD`: **15 files, +1,863/−33** (HO-019's +1,803/−33, net +60; same file set — this fix adds no files to the series) | PASS |
| **AC-8** | Evidence gate | cmd 11 | `check_bundle --strict` — **PASS (79 checks, 0 warnings)**, exit 0; **fixed point** proven: a fresh run `cmp`-exit-0 against the committed `artifacts/check_bundle.txt` (iterations 77 → 79 → stable, commands.log §AC-8) | PASS |
| **AC-9** | No perf claim; no unrelated change | diff review, §4 | timings recorded with the profile named, no claim verb; diff touches `src/deepseek/**` only (Qwen/generic path untouched — `build-deepseek` Qwen ids identical, `build-hip` binary digest unchanged) | PASS |

## 3. Profile (one profile per observation — §8 rules)

**P-DS-512**: gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 / ROCm 10.1 /
DeepSeek-MoE-16B-base **Q4_K_M** pack `f00ecd83…` / **greedy** /
`prompt_512.tokens` (512 IDs, `184bd6ed…`, the HO-017 file reused) /
`--max-new 1` / `--max-context` default → 4096 clamp / engine
`build-deepseek/strata` `32ca569e…` (post-fix) / oracle `/tmp/opencode/oracle_s5`
`a9575ffd…` (llama.cpp pin 78e05298).
The token-parity, determinism and gate results hold **on this profile**; no
transfer claimed to other quants, context lengths beyond the tested
512-prompt point, families, or hardware.

## 4. Results ↔ measurements (recorded, not claimed)

- **512-token parity**: engine r1/r2 and the oracle all emitted token
  **280**. Transcripts `artifacts/runs/`.
- **Wall time, 512 prompt + 1 token (record only — no perf claim)**:
  engine r1 **5m8.810s**, r2 **5m10.077s** (bash `time`, same invocation;
  pre-fix HO-017 reference on `3a763ad6…`: 428.671 s = 7m8.66, and the
  pre-fix build in that instance also emitted 280 — **UB is not
  determinism**, the old token value was luck of the scratch layout, not a
  contract); oracle 8 s wall (5.305 s internal). Post-fix rebuild from
  `23b4ba47b` re-produces the exact binary `32ca569e…`
  (`artifacts/rebuild-verify.txt`).
- **Token gate 16**: 0/48, signed refs reproduce.
- **Qwen**: 32 ids identical both builds.
- HO-STRATA-022 owns performance; nothing here optimises or claims speed.

## 5. Limits / not tested

- Parity was proven at the **512** prompt point (first point beyond 2× the
  old array); positions 513–4096 use the same `p < n_kv` bound on a buffer
  allocated per call — proven by code inspection (`artifacts/ac2-buffer.txt`),
  **not run** (a 4095-token run costs hours at the HO-017 rate; HO-017
  time-boxed the same arm out — same decision here, recorded not hidden).
- The `n_kv ≈ 497` cost knee (HO-020) is **not** re-attributed: after this
  fix the kernel still has a per-call O(n_kv²) shape and the guard-rail
  forbids perf claims; the knee's cause stays with HO-022's diagnosis.
- Greedy parity at `n_kv` between 257 and 511 (the first overflow region) is
  covered by the tail positions of the 512 run (every prefill position
  `pos ≥ 256` exercised the old-overflow region).
- `build-hip` untouched by design (signed control); its Qwen ids gate the
  regression, the DeepSeek path is not built into it.

## 6. Reproduce (QAQC)

1. Fetch branches: Strata `strata-021-attn-scores` @ `23b4ba47b`; workflow
   `wp/strata-021-attn-scores`. Verify pins: `git -C strata show
   20bd0c5b1:src/deepseek/ds_kernels.cu | sha256sum` = `c4339e6a…`;
   `grep -rn 'scores\[256\]' src/deepseek/` exit 1 at HEAD.
2. `cmake --build build-deepseek --target strata model_family_test
   gguf_geometry_test -j$(nproc)` from the Strata root; the binary digest
   should be `32ca569e…` (rebuildable; if toolchain drift changes it, the
   runs below are the gate).
3. Rerun cmds 4, 5, 6, 7, 9, 11 above; the verdicts must be: 512 tokens
   **280 == 280** (and r1==r2), `TOKEN GATE: PASS (0/48)`, Qwen diff exit 0
   + `d58ee239…` intact, apply-check all exit 0 with both tree identities,
   check_bundle PASS.
4. `test-output.txt` is rebuilt from raw captures by
   `scripts/assemble_test_output.sh` (concatenation only; numbers in §2
   cite the artifacts).
