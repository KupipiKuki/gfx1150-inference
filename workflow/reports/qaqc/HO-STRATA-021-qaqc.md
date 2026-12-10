# QAQC report — HO-STRATA-021

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-021 — attention score buffer overflow (`n_kv > 256`), P0 |
| **Reviewer** | QAQC (`alibaba-token-plan/glm-5.3`; coder `alibaba-token-plan/qwen3.8-flash` — different base model, per MODEL_POLICY) |
| **Date (UTC)** | 2026-12-04 → 2026-12-09 (review spanned a session suspension; every run's own timestamp is cited) |
| **Verdict** | **PASS** |
| **Scope reviewed** | Strata `strata-021-attn-scores` @ `23b4ba47be156f84a5edbc0f0411f37ea53cc58b` (base `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3`, diff 3 files `src/deepseek/**` +74/−14); workflow `wp/strata-021-attn-scores` @ `c0996909d54c39ed5805effde53dc748c0dd14df` (pinned coder HEAD, base `main` @ `f02fe95`); bundle `workflow/evidence/HO-STRATA-021/` |

## 1. Acceptance criteria re-run

Every command below was run by QAQC itself — the coder's reported numbers were
not trusted. Profile: Linux 7.0.0-42-generic, gfx1150 (Radeon 890M iGPU,
Ryzen AI 9 HX 370), ROCm 10.1 / HIP 7.16.26385 / clang 24.0.0git,
DeepSeek-MoE-16B-base **Q4_K_M** pack `f00ecd83…`, `prompt_512.tokens`
(`184bd6ed…`, 512 IDs), greedy, `--max-new 1`, 4096 context clamp — i.e.
profile **P-DS-512** as defined in the manifest §3. Strata and workflow trees
were verified clean at the pinned HEADs before and after every command
(`git status --porcelain` empty; only this report is new in the workflow repo).

| # | Criterion | Command (QAQC run) | Observed | Pass? |
|---|---|---|---|---|
| 1 | Builds; patch applies | `touch` the 3 changed sources → `cmake --build build-deepseek --target strata model_family_test gguf_geometry_test -j24`; `bash workflow/evidence/HO-STRATA-021/scripts/apply_check.sh` | forced recompile+relink exit 0 — only the pre-existing `ds_engine.cu:780 'teacher_mode'` warning (region untouched); binary **re-derived from source** = `32ca569e97e5f366084c5f60c146399c4b7bcff2f6ecc99ecf3b99d194fb32c3` (the pin); `build-hip/strata` `d58ee239…` untouched; apply-check: 0001–0005 all exit 0, series tree `c0ba8f6491…` **== `20bd0c5b1` tree**, `git apply --check 0006` exit 0, 0006 apply exit 0, series tree `dccf5b01e4…` **== `23b4ba47b` tree** | PASS |
| 2 | No fixed 256 buffer | `grep -rn 'scores\[256\]' src/deepseek/`; code review | grep **exit 1** — absent (also absent repo-wide in `*.cu/*.cuh/*.cpp/*.hpp` outside build dirs); per-position buffer is `extern __shared__ float scores[]` (`ds_kernels.cu:55`) sized `4*n_kv` at the **single** launch site (`ds_engine.cu:398`); `red[256]` is per-thread staging bounded by the fixed 256-thread block — see §3 F-2 | PASS |
| 3 | 512-token correctness | `run_engine_p512.sh r1`, `run_oracle_p512.sh`, `parity_check.sh` | oracle `gen: 280` (internal wall 7.108 s); engine r1 `gen: 280`, exit 0, wall 5m0.681s (2026-12-05T00:01→00:06Z); **identical token**; transcript clean — geometry assertions all ok, block-0 assertion "**513 positions** … max abs diff 0.000000e+00 ok" (no corruption) | PASS |
| 4 | Token gate unchanged | `OUT=/tmp/opencode/HO-STRATA-021-QAQC bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` + `python3 …/gate_check.py <OUT>/runs` (both forms run) | **TOKEN GATE: PASS (0/48)**; fresh engine gen lines == signed HO-016 refs 3/3; P1 == HO-010 run1.txt: yes; fresh engine AND oracle == stored HO-016 artifacts 3/3; `gate_check` exit 0; my fresh `token-gate.txt` is **byte-identical** (`cmp` exit 0) to the committed `artifacts/token-gate.txt` | PASS |
| 5 | Qwen regression | gate_regress AC-5 arm | Qwen 32 ids on `build-deepseek`: `diff` vs HO-007 `generated-token-ids.txt` **exit 0**; `build-hip` run cmp-identical; `build-hip/strata` re-hashed **after all runs** = `d58ee239…` (never rebuilt — verified again at review close) | PASS |
| 6 | Determinism | **both** r1 and r2 re-run by QAQC (fresh, not the coder's files); `parity_check.sh`; `cmp` r1 r2 | engine r2 `gen: 280`, exit 0, wall 4m59.531s (00:06→00:11Z); r1 == r2 (same token; **full transcripts byte-identical, `cmp` exit 0** — all dequant/assertion lines too); 16-token lines reproduce the signed refs (AC-4) | PASS |
| 7 | Patch measured | `git diff --stat 20bd0c5b1 23b4ba47b`; `git diff --stat baf16363 23b4ba47b` | per-base: **3 files, `src/deepseek/**` only, +74/−14** (`ds_kernels.cu` +63/−13, `ds_kernels.cuh` +4/−0 comment-only, `ds_engine.cu` +7/−1 launch+comment); cumulative: 15 files, +1863/−33 — HO-019's series + net +60, **same file set** (no files added by this fix) | PASS |
| 8 | Evidence gate | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-021 --strict` → `cmp` vs `artifacts/check_bundle.txt` | on the pristine committed tree: **PASS (79 checks, 0 warnings)**, exit 0; fresh run `cmp` **exit 0** vs the stored artifact — fixed point reproduced. (One transient FAIL occurred mid-review from QAQC's own re-run of `apply_check.sh` — see §3 F-1 — restored and re-verified.) | PASS |
| 9 | No perf claim; no unrelated change | diff + bundle prose review (`grep -riE 'faster|speedup|improv|quicker|wins?' manifest/hashes-notes/patch`) | no claim verbs found; walls recorded with the profile named ("record only — no perf claim"; QAQC's fresh walls 5m0.681s / 4m59.531s are records too); performance explicitly assigned to HO-STRATA-022; diff confined to `src/deepseek/**`; Qwen/generic path untouched (ids identical, `build-hip` digest unchanged) | PASS |

## 2. Diff and guard-rail review

- [x] **Diff is within scope; no unrelated files.** `git diff 20bd0c5b1..23b4ba47b`
  touches exactly `src/deepseek/ds_kernels.cu` (the kernel), `ds_kernels.cuh`
  (comment only; signature unchanged), `ds_engine.cu` (the one launch line +
  comment). Nothing in `src/core/**`, `src/program/**`, CMake, tests — the
  "stop and raise a deviation" clause was never triggered, correctly.
- [x] **No new dependencies.** No build-system change, no new includes; the
  kernel uses only `extern __shared__`, `fmaf`, `expf`, `fmaxf` — all already
  used pre-fix. No rebuild of `build-hip/` (guard rail respected; digest
  re-verified after all runs).
- [x] **No secrets/tokens.** `check_bundle` B7-secrets PASS; nothing
  credential-shaped observed in the diff, logs, or bundle.
- [x] **Tests are meaningful; no skips hidden as passes.** The 512-prompt arm
  is load-bearing: every prefill position ≥ 256 (and the generated position,
  n_kv = 513) exercises the region where the old array was out of bounds —
  the "block-0 input assertion: 513 positions … ok" line plus a byte-identical
  deterministic rerun is direct evidence of no corruption. The 16-token gate
  guards the S5/S6-signed arithmetic. Qwen guards the non-DeepSeek path. The
  one limit — positions 513–4096 proven by inspection, not run (hours of
  runtime; HO-017 time-boxed the same arm out) — is **recorded, not hidden**
  (manifest §5).
- [x] **Evidence matches the commands that were run.** `commands.log` is
  copy-paste reproducible (cwd, env, exit codes, DEC-041 `;`-joins) and keeps
  the check_bundle iterations verbatim (77 → 79 → fixed point). §13's re-run
  list executed end-to-end in this review without any disagreement.

## 3. Findings (severity order)

| # | Severity | Finding | File:line / evidence | Required action |
|---|---|---|---|---|
| 1 | **Minor** (process, not an AC) | `apply_check.sh` writes its record **directly into the committed bundle** (`OUT=$ROOT/workflow/evidence/HO-STRATA-021/patches/apply-check.txt`, `scripts/apply_check.sh:13`), unlike every other bundle script which stages to `/tmp` first (DEC-041 §2). Any reviewer following §13 verbatim transiently dirties the bundle: the regenerated file differs only in its timestamp header, so the `hashes.txt` pin breaks and `check_bundle --strict` reports `B2-hash-mismatch` + `B4-tracked` FAILs until the file is restored. This happened in this review; QAQC restored the pristine committed bytes with `git restore` (restored digest `07283e6ce2…` matches the `hashes.txt` pin) and re-ran the gate → PASS 79/0 fixed point. The check the script performs is genuine and fully reproducible (all exit codes and **both tree identities reproduced exactly**); only bundle immutability under re-run is fragile. | `scripts/apply_check.sh:13`; `/tmp/opencode/HO-STRATA-021/cb-qaqc-dirty.txt` (the transient FAIL), `git diff` header-only | None for this handoff (no AC affected). Future bundles: stage such outputs under `/tmp` per DEC-041, or have §13 name the staging copy. Flag to the auditor/architect. |
| 2 | **Minor** (observation, no action) | `red[256]` hard-codes the launch-site blockDim of 256. It is **per-thread** max staging (one slot per thread), so it does not reintroduce any `n_kv`-shaped hazard; but a future launch with > 256 threads would overflow it. The only launch site fixes 256 (`ds_engine.cu:398`). | `src/deepseek/ds_kernels.cu:56` (+ comment :78–80) | None here. Note for HO-STRATA-022, which reworks this kernel next. |
| 3 | **Minor** (observation, no action) | The bit-identity argument relies on `fmaxf` set-semantics (order/association-free for non-NaN; NaN-skipping in both orders). The only theoretical divergence is the ±0.0 sign of `max_s`, benign downstream (`expf(±0 − ±0)` = 1 exactly). | `ds_kernels.cu:66–89` vs pre-fix blob `c4339e6a…` :38–46 | None — empirically confirmed: the 16-token gate reproduces the signed S5/S6 references 3/3 and r1==r2 transcripts are byte-identical. |

**Judgements the review was asked to make:**

- **"Bit-identical per value wherever the old kernel was defined" — credible,
  verified line-by-line against the pre-fix blob** (`git show
  20bd0c5b1:src/deepseek/ds_kernels.cu`, digest `c4339e6a…` matches
  hashes-notes):
  - **P1 (per-score FMA)**: each score is the identical serial dependency
    chain `s = 0.0f; for d ascending: s = fmaf(qh[d], kh[d], s); s *= scale` —
    a single FMA chain cannot be reassociated or vectorized, so the per-`p`
    value is bit-identical no matter which thread computes it or the
    compilation context.
  - **P2 (exp + sum)**: runs on **thread 0 only, ascending `p`, the original
    two-statement body order** — the order-sensitive float sum is bit-identical.
  - **P3 (normalise)**: elementwise — identical per element.
  - **P4 (weighted sum)**: per-`d` sequential FMA over ascending `p` — the
    identical accumulation chain per output element.
  - **max**: set-based `fmaxf`, staged per thread and reduced deterministically
    by thread 0 (see F-3 for the only theoretical edge).
  - Only order-free work is parallelised (positions in P1/P3, dims in P4).
  - **Barrier/race audit**: every cross-thread step (`red[]`, `sh_max`,
    `sh_inv`, the `scores[]` phases P1→P2→P3→P4) is separated by
    `__syncthreads()`; P2's serial rewrite of `scores[]` happens while the
    other 255 threads wait at the following barrier; the early `return` is
    block-uniform (`h = blockIdx.x`) so no divergent barrier exists.
  - Scope of the claim is correctly bounded ("wherever the old kernel was
    defined, n_kv ≤ 256"); it is a code-semantics argument, **empirically
    re-confirmed** by the 16-token gate (bit-exact vs the signed S5/S6
    references) and by r1==r2 byte-identical 512 transcripts.
- **Shared-memory size at the 4096 clamp — safe, at both API and hardware
  level.** Dynamic = `4·n_kv` ≤ 16,384 B; static (`red[256]` + `sh_max` +
  `sh_inv`) = 1,032 B; total 17,416 B < the 48 KB default dynamic-shared cap
  (no `cudaFuncSetAttribute`/`hipFuncSetAttribute` opt-in needed) and < the
  device limit — QAQC probed the device with a scratch HIP program in `/tmp`
  (`sharedMemPerBlock = 65536 B` on gfx1150 / Radeon 890M). The bound chain
  holds by construction: HO-019 fit guard refuses `max_new > ctx ||
  tokens.size() > ctx − max_new` (`ds_engine.cu:707–710`); `max_context =
  min(--max-context, 4096)` (`:734`); KV cache allocated for exactly
  `max_context` rows (`:319–320`); `run_block(..., pos, pos+1)` (`:984`) →
  `n_kv = pos+1 ≤ max_context ≤ 4096`. The cache itself would fault before
  the smem bound could be exceeded.
- **3-file diff confined to `src/deepseek/**` — confirmed** (AC-7 row above;
  cumulative series adds no files).
- **"Pre-fix instance also emitted 280 — UB luck, not a contract" — honest.**
  The note (manifest §4; commands.log :45–48) surfaces an inconvenient fact
  rather than hiding it: the one recorded pre-fix 512 run (HO-017, wall
  7m08.66, binary `3a763ad6…`) happened to emit the oracle token, and the
  record explicitly refuses to treat UB output as a contract. Correct
  epistemics: the fix's case rests on UB-removal-by-construction,
  order-disciplined arithmetic, the signed 16-token gate, and determinism —
  280==280 is a sanity check, not the sole proof.
- **Perf/quality claims — none.** Walls are recorded as records with the
  profile named (the post-fix walls QAQC observed, 5m0.681s / 4m59.531s, are
  consistent with the coder's 5m8.810s / 5m10.077s as single-profile
  durations; no comparison verb is used anywhere); performance is explicitly
  assigned to HO-STRATA-022 (§2 out-of-scope, manifest §4, patch header).

## 4. Verdict and next state

**PASS.** AC-1…AC-9 all independently reproduced. Next state:
`QAQC_REVIEW → AUDIT_REVIEW` (per the state machine; DEC-018: this report is
the authoritative transition record, embedded `QAQC_TO_AUDITOR` below; the
architect mirrors the state). QAQC does not approve the release; the auditor
and architect do.

### QAQC_TO_AUDITOR record (per DEC-018)

| Field | Value |
|---|---|
| **ID / type** | `HO-STRATA-021-QAQC` / `QAQC_TO_AUDITOR` (embedded) |
| **From → To** | QAQC (`alibaba-token-plan/glm-5.3`) → Auditor |
| **Date (UTC)** | 2026-12-09 |
| **Verdict** | **PASS** — AC-1…AC-9 reproduced independently; 0 blockers, 0 majors, 3 minors (§3) |
| **Report** | `workflow/reports/qaqc/HO-STRATA-021-qaqc.md` |
| **Evidence** | `workflow/evidence/HO-STRATA-021/` (79/0 fixed point re-verified on the pristine tree) |
| **Reviewed at** | Strata `strata-021-attn-scores` @ `23b4ba47b` (base `20bd0c5b1`); workflow `wp/strata-021-attn-scores` @ `c099690` |
| **For the auditor** | (1) F-1: the §13 `apply_check.sh` re-run writes into the committed bundle — content identical modulo timestamp; QAQC restored and re-verified; decide whether future bundles must stage such outputs. (2) F-2: `red[256]`/blockDim coupling for HO-022. (3) Untested arm 513–4096 is inspection-only and honestly recorded. |

## 5. Statement

I did not modify code, tests, docs, or configuration. This report is the only
repo artifact I wrote. All my captures went to `/tmp/opencode/`
(`HO-STRATA-021/runs`, `HO-STRATA-021-QAQC/`, scratch `cb-*.txt`,
`smem_probe.cu`) — never into the committed bundle; the one transient bundle
mutation (F-1) was caused by the coder's own script as invoked per §13, was
content-identical but for the timestamp, and was reverted with
`git restore` to the pinned bytes (`07283e6ce2…`, matching `hashes.txt`).
Both repositories were verified clean at the pinned HEADs at review close
(the workflow repo shows only this untracked report); the binaries are
`build-deepseek/strata` `32ca569e…` and `build-hip/strata` `d58ee239…`.
