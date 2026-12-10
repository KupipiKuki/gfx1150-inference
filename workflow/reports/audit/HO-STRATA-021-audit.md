# Audit report — HO-STRATA-021

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-021 — DeepSeek attention score buffer overflow (`scores[256]` → dynamic shared `4·n_kv`), P0 |
| **Reviewer** | Auditor (`opencode-go/minimax-m3.1-flash`) |
| **Date (UTC)** | 2026-12-10 |
| **Verdict** | **PASS** — `AUDITOR_TO_ARCHITECT` (3 non-blocking conditions, §5) |
| **Evidence reviewed** | `workflow/evidence/HO-STRATA-021/` |
| **QAQC report** | `workflow/reports/qaqc/HO-STRATA-021-qaqc.md` (PASS, 2026-12-09) |

## 0. Pins audited (all re-verified by me, not taken on trust)

| Pin | Value | My verification |
|---|---|---|
| Workflow branch | `wp/strata-021-attn-scores` @ `c099690` (base `main` @ `f02fe95`) | `git rev-parse c099690` → `c0996909d54c39ed5805effde53dc748c0dd14df`; `git rev-parse f02fe95` → `f02fe95a6fcd437399824932996121f962b4bd8d`; tree clean apart from the two untracked review reports (QAQC's and mine) |
| Strata branch | `strata-021-attn-scores` @ `23b4ba47b` (base `20bd0c5b1`) | `git -C strata rev-parse HEAD` → `23b4ba47be156f84a5edbc0f0411f37ea53cc58b`; base `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3`; `git status --porcelain` empty before and after my runs |
| Strata delta | **only** `src/deepseek/**`, 3 files, **+74 / −14** | `git diff --stat 20bd0c5b1 23b4ba47b` → `ds_engine.cu +8/−1`, `ds_kernels.cu +76/−13`, `ds_kernels.cuh +4/−0`; `3 files changed, 74 insertions(+), 14 deletions(-)` |
| Engine binary | `build-deepseek/strata` = `32ca569e97e5f366084c5f60c146399c4b7bcff2f6ecc99ecf3b99d194fb32c3` | `sha256sum` → matches `hashes-notes.txt` |
| Signed control | `build-hip/strata` = `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` | `sha256sum` → **unchanged** (never rebuilt) |
| Oracle | `/tmp/opencode/oracle_s5` = `a9575ffd3ae6bde3126b39c1e17b72264dff3169b23c8a1070976d57f691d169` | `sha256sum` → matches the pin |
| Pack | DeepSeek-MoE-16B Q4_K_M = `f00ecd83d2fc4f28d1d5531c9583ed9c07452263c84590167bbe014f65c330f5` | `sha256sum` → matches the pin |
| 512 prompt | `HO-STRATA-017/prompts/prompt_512.tokens` = `184bd6ed5d5c3726d4ba13245d7da2397d7b073e9e512e6f1d9d4436a742a41b` | `sha256sum -c hashes.txt` → OK |

Model separation holds (DEC-006 / `workflow/check_model_policy.py --strict` → **PASS**,
"role-model exclusivity holds (R1, R2, R4, R6)"): architect
`opencode-go/deepseek-v4.1-flash`, coder `alibaba-token-plan/qwen3.8-flash`,
QAQC `alibaba-token-plan/glm-5.3`, auditor `opencode-go/minimax-m3.1-flash` — four
different base families. My model is recorded as required.

## 1. Evidence verification

I re-ran the acceptance myself from the pinned trees. **Neither the coder's numbers nor
QAQC's were trusted**; where a re-run was cheap I repeated it, and where it was not
(≥5 min of GPU) I ran it in the background and read the raw transcripts.

- [x] **Manifest complete; commands reproducible.** `manifest.md` has every mandated
      section (§0 the fix, §1 commands with cwd/env/exit/output-file, §2 AC↔evidence,
      §3 the profile, §4 results↔measurements, §5 limits); `commands.log` (154 lines,
      copy-paste, cwd + `LD_LIBRARY_PATH` per command, DEC-041 `;`-joins),
      `test-output.txt` (243 lines), `artifacts/` (9 top-level + 30 files in
      `runs/`),
      `patches/0006-attn-scores.patch` + `apply-check.txt`, `scripts/` (7 files),
      `hashes.txt` (66 entries), `hashes-notes.txt`. Every file the handoff §5 names is
      present.
- [x] **Outputs raw; failures and skips kept verbatim.** `commands.log` §AC-8 records
      the fixed-point iterations **including the failures** — `cb1` FAIL (84 checks, 9
      warnings), `cb2` FAIL (83, 5), `cb3` FAIL (77, 0), then `cb4`/`cb5` PASS and the
      expected `cmp exit 1` line at :150 — instead of hiding them. `test-output.txt`
      keeps the compiler warning (`unused variable 'teacher_mode'`) verbatim. The
      un-run 513–4096 arm is recorded as a limit (manifest §5), not as a pass.
- [x] **Artifacts/hashes match the manifest.** `sha256sum -c workflow/evidence/HO-STRATA-021/hashes.txt`
      from the repo root → **66 OK, 0 FAILED**. All four workflow commit pins and all
      six Strata before/after blob digests re-derived by me with
      `git show <sha>:<path> | sha256sum` — **every one matches** the recorded cell
      (`b50f3e63…`, `9c9b0607…`, `f81e51da…`, `71e3f5f4…`; `c4339e6a…`/`5e2c3a68…`,
      `8b95307f…`/`ab450549…`, `58a7aab6…`/`97ff341b…`). The three machine-local
      binaries re-hashed: `32ca569e…`, `d58ee239…`, `a9575ffd…`.
- [x] **Environment recorded.** `artifacts/env.txt`: Linux 7.0.0-42-generic, HIP
      7.16.26385, AMD clang 24.0.0git, cmake 3.28.3, gcc 13.3.0, Python 3.14.10,
      24 cores; manifest header adds ROCm 10.1 at `/opt/rocm/core-10.1`, gfx1150 /
      Radeon 890M / Ryzen AI 9 HX 370, and the `LD_LIBRARY_PATH` split between the
      engine and the llama.cpp oracle. I re-ran the same probes on this machine and
      they agree (Linux Mint 22.3, kernel 7.0.0-42-generic).
- [x] **No secrets.** My own scan of the bundle, the handoff and the QAQC report for
      `ghp_`/`github_pat_`/`sk-`/`AKIA`/`BEGIN … PRIVATE KEY`/`xox[baprs]-`/`api_key=`
      /`Bearer …`/`password=` → **no hits**; the gate's own `B7-secrets no
      credential-shaped strings` is the only match.

### 1.1 AC-1 — the patch applies (re-run by me)

I replicated `apply_check.sh` **with the output staged to `/tmp`** (the script's own
`OUT=` points into the committed bundle — see finding **A-1**), so the bundle was never
dirtied:

| Step | Result |
|---|---|
| 0001…0005 apply on worktree `baf16363` | exit **0, 0, 0, 0, 0** |
| series tree `c0ba8f6491311527e8e0621a4cd061602c879a89` vs `20bd0c5b1^{tree}` | **== exact** |
| `git apply --check 0006` | exit **0** |
| 0006 apply | exit **0** |
| series(0001…0006) tree `dccf5b01e460be4302fda5cc5882f54cb68f6e22` vs `23b4ba47b^{tree}` | **== exact** |

Both tree identities reproduce exactly. Additionally, the committed patch file is
byte-identical to `git format-patch --stdout 20bd0c5b1..23b4ba47b` (diff of the two
bodies → **no differences**), and its file list is exactly
`src/deepseek/{ds_engine.cu, ds_kernels.cu, ds_kernels.cuh}`.

### 1.2 AC-2 — the fixed 256-float buffer is gone (verified in the source)

- `grep -rn 'scores\[256\]' src/deepseek/` → **exit 1** (absent, comments included).
  Repo-wide over `*.cu/*.cuh/*.cpp/*.hpp` outside build dirs → also exit 1.
- The buffer is now `extern __shared__ float scores[]` (`ds_kernels.cu:55`) — dynamic
  shared memory sized **from the call's `n_kv`**, not a fixed local array.
- **One launch site**: `grep -rn 'k_mha_decode' src/` → the only `<<<…>>>` is
  `ds_engine.cu:398`:
  `D::k_mha_decode<<<n_head, 256, (size_t) n_kv * sizeof(float), …>>>`.
- **The size chain holds**, line by line, in the shipped (non-diag) build:
  - fit guard `ds_engine.cu:709–719`: `ctx = min(o.max_context, 4096)`;
    refuse when `max_new > ctx || tokens.size() > ctx - max_new` → so
    `n_prompt + max_new ≤ 4096`;
  - clamp `ds_engine.cu:734`: `max_context = min(o.max_context, 4096)`;
  - KV cache allocated for exactly `max_context` rows (`:319–320`);
  - the only non-diag caller is `run_block(m, b, l, pos, pos + 1, …)` (`:984`) with
    `n_total = n_prompt + max_new ≤ 4096` → `n_kv = pos + 1 ≤ 4096`;
  - ⇒ `smem = 4·n_kv ≤ 16 384 B`.
  I confirmed the two *other* `run_block` callers (`:850`, `:904`) sit inside
  `#ifdef STRATA_DEEPSEEK_DIAG` (`:781–910`) and are **not compiled into the shipped
  binary** — the branch's unique string `file too short` is absent from
  `build-deepseek/strata` (`strings | grep -c` → 0).
- **Shared-memory budget.** Static = `red[256]` (1 024 B) + `sh_max` (4 B) + `sh_inv`
  (4 B) = **1 032 B**; dynamic ≤ **16 384 B**; total **17 416 B**. The bundle's "48 KB"
  figure is the CUDA default; I probed the actual device with a scratch HIP program
  (`/tmp/opencode/HO-STRATA-021-AUDIT/smem_probe.cu`):
  `sharedMemPerBlock=65536 sharedMemPerBlockOptin=65536 maxThreadsPerBlock=1024` on
  gfx1150 / Radeon 890M. 17 416 B is under **both** bounds, so no
  `hipFuncSetAttribute` opt-in is needed — the kernel's comment is right.

### 1.3 AC-3 — 512-token parity (re-run by me, from scratch)

My own oracle + engine runs, staged in `/tmp/opencode/HO-STRATA-021-AUDIT/runs`
(never the bundle), using the same pack, the same committed
`prompt_512.tokens`, `--max-new 1`, greedy, default 4096 clamp:

| Run | Result |
|---|---|
| oracle (`--n 1`) | **exit 0**, `gen: 280` (internal `wall_s: 5.326`) |
| engine r1 | **exit 0**, `gen: 280`, wall `5m28.339s` |
| engine r2 | **exit 0**, `gen: 280`, wall `5m2.674s` |
| r1 vs r2 | `cmp` **exit 0** — full transcripts byte-identical |
| `parity_check.sh` on **my** staging | **exit 0** — `AC-3: PASS`, `AC-6: PASS` |
| my r1 / r2 vs the **committed** bundle transcripts | `cmp` **exit 0** — byte-identical to `artifacts/runs/engine_p512_r{1,2}.txt` |
| my oracle vs the committed oracle transcript | differs on **one line only** — the oracle's own `wall_s: 5.326` vs `5.305`; the `gen: 280` line is identical |

⇒ **280 == 280.** The old-overflow region **is** exercised: the transcript carries
`block-0 input assertion: 513 positions, residual vs direct token_embd row dequant
(type 12): max abs diff 0.000000e+00 ok`, i.e. the run walked `pos` 0…512, so
`n_kv` reached 513 and every prefill position ≥ 256 wrote/read the region the old
256-float array could not hold. My two engine transcripts being byte-identical to the
ones the coder committed (a different session, a different day) is a second,
independent determinism datum.

### 1.4 AC-4/AC-5/AC-6 — regression arms (re-run by me)

`bash workflow/evidence/HO-STRATA-019/scripts/gate_regress.sh` with
`OUT=/tmp/opencode/HO-STRATA-021-AUDIT/gate` (the driver honours `OUT`, so the
committed HO-019 bundle is untouched — the same staging discipline the coder used):

- driver **exit 0**, `regress summary: 0 failures`;
- `TOKEN GATE: PASS (0/48)`, `gate_check exit: 0`; the fresh engine **and** oracle
  gen lines reproduce the signed HO-016 references 3/3, and P1 equals the HO-010
  reference line. My fresh `token-gate.txt` is **`cmp`-byte-identical** to the
  committed `artifacts/token-gate.txt` (exit 0);
- Qwen: `qwen build-deepseek/strata exit: 0 | ids: 32`,
  `qwen build-hip/strata exit: 0 | ids: 32`, `cmp deepseek-vs-hip: identical`,
  `diff build-deepseek vs HO-007 exit: 0 (expect 0)` → the 32 IDs are unchanged; my
  fresh `.ids` file is `cmp`-identical to
  `HO-STRATA-007/artifacts/generated-token-ids.txt` (32 IDs);
- `build-hip/strata` re-hashed **after all runs** → `d58ee2398596…` (never rebuilt);
- `model_family_test` and `gguf_geometry_test` → **exit 0**.

### 1.4b AC-1 (second half) — the binary is a function of the committed source (re-run by me)

`touch src/deepseek/{ds_kernels.cu,ds_kernels.cuh,ds_engine.cu}` then
`cmake --build build-deepseek --target strata model_family_test gguf_geometry_test -j24`
→ **exit 0** (only the pre-existing `ds_engine.cu:780 'teacher_mode'` warning, in a
region this fix does not touch). Re-derived digests:

| Binary | Re-derived | Pin | Match |
|---|---|---|---|
| `build-deepseek/strata` | `32ca569e97e5f366084c5f60c146399c4b7bcff2f6ecc99ecf3b99d194fb32c3` | `32ca569e…` | **yes** |
| `build-deepseek/model_family_test` | `e12fa2273f80e5bbf459fe616dfbfe2fe12474f458fec045ce4e1f19866046cb` | `e12fa227…` (HO-019) | **yes** |
| `build-deepseek/gguf_geometry_test` | `af8a8360478c9badc07d1b3d79afbde6fb6907ca92e1dffa0fba9c1e7d35235e` | `af8a8360…` (HO-019) | **yes** |
| `build-hip/strata` | `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` | `d58ee239…` | **yes** (never rebuilt) |

So the binary that produced every run in the bundle is byte-for-byte the build of the
committed source at `23b4ba47b` — the coder's "rebuild re-derives `32ca569e…`" claim
holds, and I re-derived it myself.

### 1.5 AC-7 — patch measured

`git diff --stat 20bd0c5b1 23b4ba47b` → **3 files, `src/deepseek/**` only, +74/−14**
(`ds_engine.cu` 7/1, `ds_kernels.cu` 63/13, `ds_kernels.cuh` 4/0 — the last is
comment-only, the kernel signature is unchanged). Cumulative series
(`baf16363..23b4ba47b`) = 15 files, +1 863/−33 — HO-019's series plus net +60 over the
**same file set**; this fix adds no file to the series.

### 1.6 AC-8 — evidence gate, fixed point (re-run by me)

`python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-021 --strict`
→ **exit 0**, `RESULT: PASS (79 checks, 0 warnings)`; `cmp` against the committed
`artifacts/check_bundle.txt` → **exit 0**. The fixed point is real, not a stale
artifact. After my re-runs the bundle is still clean (`git status --porcelain
workflow/evidence/HO-STRATA-021/` → empty) and `sha256sum -c hashes.txt` → 66 OK / 0
FAILED.

### 1.7 AC-9 — no performance claim, no unrelated change

Grep of the bundle prose, the handoff and the patch for
`faster|speedup|quicker|improv(e|ed|ement)|boost|accelerat|wins?` → only negations
("no perf claim", "record only", "HO-STRATA-022 owns performance"). Wall times are
recorded **with the profile named** and no comparison verb is used anywhere — correct,
and required: the fix also changed the launch geometry (1 block × 16 threads →
16 blocks × 256 threads), so the pre/post wall difference (7:08.66 pre-fix vs
5m8.810s/5m10.077s post-fix, both on P-DS-512) is a **record, not a result**.

For the record, my own walls on the same profile were `5m28.339s` (r1) and
`5m2.674s` (r2) — the same order as the coder's two, and the spread between runs
(≈5 min 3 s … 5 min 28 s) is the reason no timing may be turned into a claim. The
pre/post difference (~28 %) is **not** asserted here in either direction; performance
is HO-STRATA-022's, and this handoff neither measures nor claims it.

## 2. Claim and scope audit

- [x] **Every claim cites a command and an output.** The manifest §2 table maps each
      AC to command numbers → artifact file; `commands.log` carries the exit codes.
      My own re-runs in §1 above are the independent copy of the same mapping.
- [x] **One profile per claim.** Profile **P-DS-512** (gfx1150 / Radeon 890M / Ryzen
      AI 9 HX 370 / ROCm 10.1 / DeepSeek-MoE-16B-base Q4_K_M `f00ecd83…` / greedy /
      `prompt_512.tokens` / `--max-new 1` / 4096 clamp / engine `32ca569e…` / oracle
      `a9575ffd…`) is named in the manifest §3 and every claim is scoped to it. No
      transfer to other quants, contexts, families or hardware is asserted; the
      513–4096 arm is stated as **not run** (inspection only).
- [x] **Scope matches the handoff; no silent expansion.** 3 files, all
      `src/deepseek/**`; `src/core/**`, `src/program/**`, CMake, tests untouched — the
      "stop and raise a deviation" clause was correctly never triggered. No new
      dependency. No `STRATA_DEEPSEEK_DIAG` change.
- [x] **Guard rails respected.** Only `ds_kernels.cu` (kernel), `ds_kernels.cuh`
      (comment) and `ds_engine.cu` (one launch line + comment) changed; `build-hip/`
      was not rebuilt (`d58ee239…` before, during and after all runs); no perf or
      quality claim; no secret. The 512 parity was **not** tuned to pass — the prompt
      is the HO-017 file reused byte-for-byte and the oracle and engine received the
      same expansion.
- [x] **Rework history closed or named.** None: this is the first pass. QAQC returned
      PASS on 2026-12-09 with 0 blockers / 0 majors / 3 minors; no `RW-HO-STRATA-021-*`
      exists and none is needed for the code (the three minors are process/observation
      items, §4).

## 3. Judgements I was asked to make

### 3.1 "Bit-identical where the old kernel was defined (`n_kv ≤ 256`)" — **credible**

I read the pre-fix blob (`git show 20bd0c5b1:src/deepseek/ds_kernels.cu`, digest
`c4339e6a…`) against the post-fix kernel line by line:

| Step | Pre-fix (scalar, thread-per-head) | Post-fix | Identical? |
|---|---|---|---|
| P1 score | `s=0; for d asc: s=fmaf(qh[d],kh[d],s); s*=scale` | same chain, one thread per position | **Yes** — a single FMA dependency chain cannot be reassociated or vectorised; the per-`p` value is bit-identical regardless of which thread computes it |
| max | serial `fmaxf` fold over `p` ascending | per-thread fold over a stride, then thread 0 folds `red[0..255]` ascending | **Yes** — `fmaxf` is a max over a set: associative/commutative for non-NaN, NaN-skipping in both orders; `-INFINITY` is the identity for threads with no position |
| P2 exp+sum | `sum=0; for p asc: scores[p]=expf(scores[p]-max_s); sum+=scores[p];` | **thread 0 only**, ascending `p`, the same two-statement body order | **Yes** — float addition is order-sensitive, so the sum stays serial; bit-identical |
| P3 scale | `scores[p] *= inv_sum` | elementwise, parallel | **Yes** |
| P4 weighted | per `d`: `acc=0; for p asc: acc=fmaf(scores[p],vh[d],acc)` | one thread per `d`, same ascending-`p` FMA chain | **Yes** — the per-`d` accumulation order is unchanged |

**Race/barrier audit** (mine, not the coder's): P1 writes `scores[p]` for disjoint `p`
per thread → `red[tid]=lmax` (own slot) → `__syncthreads()` (:55) → thread 0 reduces
into `sh_max` → `__syncthreads()` (:61) → thread 0 rewrites `scores[]` in P2 while the
other 255 threads wait at the barrier (:74) → P3 elementwise → `__syncthreads()` (:79)
→ P4 reads the whole array. Every cross-thread step is separated by a barrier; the
only early `return` (`h >= n_head`) is **block-uniform** (`h = blockIdx.x`), so there is
no divergent barrier and no race on `scores[]`.

**The one theoretical divergence is the ±0.0 sign of `max_s`**, exactly as QAQC's F-3
says: `fmaxf(+0.0, −0.0)` may return either operand, so a tree-fold and a serial
fold could differ in the *sign* of a zero maximum. It is **benign downstream**: for
any `x ≠ ±0`, `x − (+0.0)` and `x − (−0.0)` are the same float; for `x = ±0` the
difference is `±0.0`, and `expf(±0.0) = 1.0` exactly — so `scores[p]`, the sum and
every downstream value are bit-identical either way. The claim is **credible**, and it
is **empirically re-confirmed** by the signed 16-token gate (0/48, bit-exact against
the S5/S6 references) and by my r1 == r2 byte-identical 512 transcripts.

### 3.2 "The pre-fix instance also emitted 280 — UB luck" — **honest**

I verified the underlying fact rather than taking it on trust:
`workflow/evidence/HO-STRATA-017/artifacts/runs/p512r1.transcript.txt` ends
`block-0 input assertion: 513 positions … max abs diff 0.000000e+00 ok` /
`gen: 280`, and `p512r1.time.txt` records `Elapsed (wall clock) time: 7:08.66`,
`Exit status: 0` — i.e. the **pre-fix** build (`3a763ad6…`) happened to produce the
oracle token at 513 positions. The coder surfaced this inconvenient fact in
`commands.log` :45–48 and manifest §4 rather than hiding it, and explicitly refuses
to treat UB output as a contract ("UB is not determinism … the old token value was
luck of the scratch layout, not a contract"). **That is correct epistemics**, and it
matters for how the 512 parity should be read:

- the 512 parity is a **sanity check**, not the proof of the fix;
- the proof of the fix is (a) UB removed **by construction** — the buffer is sized
  from `n_kv` and `scores[p]` is in-bounds for every `p < n_kv` up to the 4096 clamp,
  (b) the **signed** 16-token gate proving the arithmetic is unchanged where the old
  kernel was defined, and (c) determinism.

A note in the same spirit: HO-017's bundle also preserves a **killed** 512 run
(`p512r1-killed.transcript.txt`, truncated before the assertion) — failures are kept
in the record rather than deleted, which is the behaviour the evidence rules ask for.

### 3.3 QAQC's F-1 — `apply_check.sh` writing into the committed bundle

**Not a blocker for this handoff; a process note for future bundles.** The defect is
real and I confirmed it in the source: `scripts/apply_check.sh:13` sets
`OUT=$ROOT/workflow/evidence/HO-STRATA-021/patches/apply-check.txt`, and line 21
embeds `$(date -u +%FT%TZ)` in the record — so any reviewer who follows handoff §13
verbatim **transiently rewrites a hashed bundle file** and breaks the `hashes.txt` pin
(`check_bundle --strict` then reports `B2-hash-mismatch` + `B4-tracked` FAILs) until
the pristine bytes are restored. QAQC hit it, restored with `git restore`, and
re-verified the 79/0 fixed point.

Why it is not a blocker here:

1. **No AC is affected.** The check the script performs is genuine and fully
   reproducible — I reproduced both tree identities and all exit codes myself (§1.1).
2. **The committed bundle is pristine and verified.** 66/66 hashes OK, `check_bundle
   --strict` PASS (79/0) at a `cmp`-verified fixed point, `git status` clean — I
   re-verified all of it *after* my own re-runs.
3. **The failure mode is transient and self-announcing**, and the reviewer caught it
   and restored the exact pinned bytes (`07283e6ce2…`).

The **required action** is forward-looking: bundle scripts must stage their outputs
under `/tmp` and copy in (DEC-041 §2), as every other script in this bundle already
does — `apply_check.sh` is the only one that writes into the committed tree. I did
**not** modify it (the auditor may not edit code/docs/config); the architect should
carry it into HO-STRATA-022's evidence instructions, and §13 should name a staging
copy. Note also that my own §1.1 replication was done exactly that way (staged to
`/tmp`), so the auditor's copy of the check did not touch the bundle.

## 4. Findings

| # | Severity | Finding | Evidence | Required action | Owner |
|---|---|---|---|---|---|
| **A-1** | Minor (process) | `scripts/apply_check.sh:13` writes its record **into the committed bundle** and stamps it with a timestamp (`:21`), so a reviewer following §13 verbatim transiently breaks the `hashes.txt` pin until the bytes are restored. It is the only script in this bundle that does not stage to `/tmp` (DEC-041 §2). | `scripts/apply_check.sh:13,21`; QAQC §3 F-1; my §1.1 replication staged to `/tmp` → bundle stayed clean | **None for this handoff** (no AC affected; the committed bundle verifies 79/0, 66/66). **Future bundles (HO-STRATA-022 onward):** stage such outputs under `/tmp`; and/or have the handoff §13 name the staging copy. | Architect (next handoff) / coder (future bundle) |
| **A-2** | Minor (observation) | `red[256]` (`ds_kernels.cu:56`) hard-codes the launch site's `blockDim.x = 256`. It is **per-thread** staging (one slot per thread), so it is not an `n_kv`-shaped hazard and no `n_kv`-dependent overflow exists — but a future launch with > 256 threads would overflow it, and the `red[]`/launch coupling is now split across two files. | `ds_kernels.cu:56` (+ comment :78–80), `ds_engine.cu:398` | None here. **Note for HO-STRATA-022**, which reworks this kernel next: keep `blockDim.x` and `red[]` in one place, or size `red[]` from `blockDim.x`. | Architect → HO-STRATA-022 |
| **A-3** | Minor (observation) | The bit-identity argument rests on `fmaxf` set-semantics; the only theoretical divergence is the ±0.0 sign of `max_s`, which is benign downstream (`expf(±0) = 1` exactly). | §3.1 above; QAQC §3 F-3 | None — empirically confirmed by the 16-token gate (bit-exact vs the signed S5/S6 references) and by r1 == r2 byte-identical transcripts. | — |
| **A-4** | Minor (limit, recorded not hidden) | The arm **513–4096 is proven by inspection, not by execution** (a 4095-token prefill costs hours at the HO-017 rate; HO-017 time-boxed the same arm out). | manifest §5; QAQC §2 | None. The limit is stated in three places (manifest §5, handoff §11, QAQC §2) — keep it visible in the final record rather than let it disappear into "done". | Architect (final record) |
| **A-5** | Minor (process) | The coder added the `STATUS.md` row (1 line) on its own commit `c099690`; the workflow document assigns the status board to the architect/auditor. The row's content is accurate and matches the handoff. | `git diff --stat f02fe95 c099690` → `workflow/STATUS.md | 1 +`; `workflow/STATUS.md:26` | None — cosmetic; noted so the architect's merge knows the row came from the coder. | Architect (merge) |

## 5. Verdict

**PASS.** HO-STRATA-021 is a correct, minimal, well-evidenced **correctness** fix, and
the evidence supports the claims.

- The defect is real and the fix removes it **by construction**: the fixed
  256-float local array is gone (`grep 'scores\[256\]'` → exit 1, repo-wide too), the
  per-position buffer is dynamic shared memory sized `4·n_kv` from the call's own
  `n_kv` at the **single** launch site, and the fit-guard → 4096-clamp → `pos+1` chain
  bounds `n_kv ≤ 4096` ⇒ 16 384 B dynamic + 1 032 B static = 17 416 B, under both the
  48 KB CUDA default and the device's own 64 KB (probed by me).
- The arithmetic was **not** changed where the old kernel was defined: the FMA
  chains, the serial exp+sum, the per-`d` accumulation and the elementwise scale all
  keep their original order; only order-free work was parallelised, and the barrier
  structure is race-free (§3.1).
- AC-1…AC-9 were **independently reproduced by me** from the pinned trees: patch
  applies with **both tree identities exact**; **280 == 280** on my own oracle/engine
  runs with the old-overflow region exercised (513 positions) and `cmp` r1 r2 → 0;
  token gate **0/48**; Qwen 32 IDs identical; `build-hip` `d58ee239…` untouched; both
  test binaries exit 0; diff 3 files `src/deepseek/**` only, +74/−14;
  `check_bundle --strict` **PASS (79 checks, 0 warnings)** at a `cmp`-verified fixed
  point; 66/66 hashes OK; no secrets; one profile per claim; **no performance or
  quality claim**.
- The scope and the guard rails held; no silent scope drift; no deviation was needed.

**Conditions for the sign-off (all non-blocking, none of them a rework):**

- **C-1 — the F-1 process note (A-1).** The bundle script `apply_check.sh` must
  stop writing into the committed tree: from HO-STRATA-022 onward, bundle scripts
  stage to `/tmp` (DEC-041 §2) and the handoff §13 names the staging copy. The
  architect should record this in `DECISIONS.md` so it is not re-learned per
  handoff. *This handoff's committed bundle is verified clean and needs no fix.*
- **C-2 — the `red[256]` coupling note for HO-022 (A-2).** The per-thread staging
  array `red[256]` and the launch's `blockDim.x = 256` are now coupled across two
  files; HO-STRATA-022 reworks this kernel next and must not silently change the
  block size. Carry the note into the HO-STRATA-022 handoff's scope/guard rails.
- **C-3 — the `fmaxf` ±0 edge (A-3).** The bit-identity claim is bounded by
  `fmaxf`'s set semantics; the only theoretical divergence is the sign of a zero
  maximum, which is benign downstream (`expf(±0) = 1` exactly). The architect should
  keep that bound visible in the final record — the claim is "bit-identical where the
  old kernel was defined", not "bit-identical unconditionally".

**State transition: `AUDIT_REVIEW` → `ARCHITECT_APPROVAL`.**
This report and `workflow/evidence/HO-STRATA-021/` are the record.

**`AUDITOR_TO_ARCHITECT`** — the architect reviews the criteria, the evidence and this
audit, then signs `templates/ARCHITECT_APPROVAL.md`. The auditor does not
final-approve and does not merge.

## 6. Owner-task oversight

Not applicable — HO-STRATA-021 is an architect-issued work package (HO-020 diagnosis →
HO-021 P0 fix), not an owner task. No `OT-*` record is affected by this audit.

## 7. Statement

I did not modify code, tests, docs or configuration. **This report is the only
artifact I wrote.** I left the handoff, `STATUS.md`, `DECISIONS.md`, the evidence
bundle and the QAQC report untouched; the Strata tree is clean at `23b4ba47b` and the
workflow tree is clean at `c099690` apart from the untracked QAQC report and this
report.

My scratch is under `/tmp/opencode/HO-STRATA-021-AUDIT/` (512-token oracle/engine
transcripts, the regression-driver staging, the fresh `check_bundle` run, the
`apply-check` replication, the shared-memory probe) — scratch, not repo state. The one
apply-check worktree I created (`/tmp/opencode/ho021-audit-apply-check`) was removed
by the script (`worktree remove exit: 0`).

The report is deliberately **left uncommitted in the working tree** on
`wp/strata-021-attn-scores`, so that the branch pin I audited (`c099690`) stays
exact; the architect should commit it with the QAQC report at merge, after sign-off.

Model: `opencode-go/minimax-m3.1-flash` (auditor). Architect
`opencode-go/deepseek-v4.1-flash`, coder `alibaba-token-plan/qwen3.8-flash`,
QAQC `alibaba-token-plan/glm-5.3` — different base models, per DEC-006.
