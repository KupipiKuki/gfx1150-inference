# Audit report — HO-STRATA-022

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-022 — DeepSeek performance fix: LM-head residency + fused decode, P1 |
| **Reviewer** | Auditor (`opencode-go/minimax-m3.1-flash`, provider `opencode-go`; DEC-059 seat) |
| **Date (UTC)** | 2026-12-14 |
| **Verdict** | **PASS** — `AUDITOR_TO_ARCHITECT` (5 non-blocking conditions, §4) |
| **Evidence reviewed** | `workflow/evidence/HO-STRATA-022/` (87 files; `hashes.txt` = 88 entries = 86 bundle files + 2 external references; `check_bundle --strict` **97 checks / 0 warnings**) |
| **QAQC report** | `workflow/reports/qaqc/HO-STRATA-022-qaqc.md` (PASS, 2026-12-13; 2 minor + 2 info findings) |
| **Audited pins** | workflow `wp/strata-022-perf-fix` @ **`115f0cc`** (audited tip; `aa4e1fc` = later DEC-059 seat/config commit, out of scope) · Strata `strata-022-perf-fix` @ **`9e12096de4771778a85f898c348b1a60059827ce`** (base `23b4ba47b`) · engine `build-deepseek/strata` = **`de2d7744…`** · control `build-hip/strata` = **`d58ee239…`** |
| **Model / seat history** | Auditor `opencode-go/minimax-m3.1-flash` (DEC-059, 2026-12-14: the `alibaba-token-plan` quota and then the free `opencode` tier were both exhausted, so the seats returned to `opencode-go`). Coder ran on the exhausted `alibaba-token-plan/qwen3.8-flash`; QAQC ran on the DEC-058 temporary free seat `opencode/nemotron-3.5-super-vl-free`; architect `opencode-go/deepseek-v4.1-flash` throughout. `workflow/check_model_policy.py --strict` → **PASS** ("role-model exclusivity holds (R1, R2, R4, R6)"; families deepseek / qwen3.8 / glm / minimax). |

## 0. Pins audited (re-verified by me, not taken on trust)

| Pin | Value | My verification |
|---|---|---|
| Workflow branch | `wp/strata-022-perf-fix` @ `115f0cc` (audited tip); branch HEAD `aa4e1fc` | `git rev-parse 115f0cc` → `115f0cc…`; `git diff --stat 115f0cc HEAD -- workflow/evidence/HO-STRATA-022 workflow/reports/qaqc/` → **empty** (the DEC-059 commit touches only `.opencode/agents/*`, `MODEL_POLICY.md`, `DECISIONS.md`); evidence + QAQC trees identical at both |
| Strata branch | `strata-022-perf-fix` @ `9e12096de4771778a85f898c348b1a60059827ce`, base `23b4ba47be156f84a5edbc0f0411f37ea53cc58b` | `git -C strata rev-parse HEAD` → `9e12096de…`; `git status --porcelain` **empty** before, during and after all my runs (I created and removed one apply-check worktree) |
| Strata delta | **only** `src/deepseek/**`, 3 files, **+213 / −3** | `git diff --stat 23b4ba47b 9e12096de` → `ds_engine.cu` 58, `ds_f32_matvec.cu` 141, `ds_f32_matvec.cuh` 17; `git diff --name-only … \| grep -v '^src/deepseek/' \| wc -l` → **0** |
| Engine binary | `build-deepseek/strata` = `de2d7744cc222402e161eba93fb8b3f004685c76a421fcaa8fbf1ae8a7f09c03` | `sha256sum` → matches the pin **before and after** all my runs (I never rebuilt) |
| Signed control | `build-hip/strata` = `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` | `sha256sum` → **unchanged** before and after my runs (never rebuilt; guard rail honoured) |
| Pack | DeepSeek-MoE-16B-base Q4_K_M = `f00ecd83d2fc4f28d1d5531c9583ed9c07452263c84590167bbe014f65c330f5` | `sha256sum` → matches the handoff §3 pin |
| Prompts | 512 = `184bd6ed5d5c3726d4ba13245d7da2397d7b073e9e512e6f1d9d4436a742a41b`; 2048 = `bf7353bc2219c40e875887bf50520b1d2d786e2eb7c977ed7e4292a20df176a0` | `sha256sum` → matches the pins in `commands.log` |
| Oracle | `/tmp/opencode/oracle_s5` = `a9575ffd3ae6bde3126b39c1e17b72264dff3169b23c8a1070976d57f691d169` | **digest pinned in `commands.log`, binary no longer on the host** (`/tmp/opencode` was emptied between the sessions). The oracle *reference outputs* survive in the signed HO-016 artifact and in the bundle's `oracle_p512.txt` — see A-3. |
| Patch | `patches/0007-perf-fix.patch` = `5c75faaeb1ba5ab43583bfe7496c77c6c00505fb390eb2eac0d9f3ab3344d23a` | `sha256sum` → matches `hashes.txt` and the `apply-check.txt` record |

## 1. Evidence verification

I re-ran the acceptance myself from the pinned trees and the pinned binary. **Neither the
coder's numbers nor QAQC's were trusted**; every cheap check was repeated, and where it was
not cheap (the 2048 prompt arms, the before-queue, the AC-7 profile) I verified the
arithmetic and the artifacts instead of the run.

- [x] **Manifest complete; commands reproducible.** `manifest.md` carries the mandated
      sections (§0 what the bundle proves, §1 commands with cwd/env/exit/output file, §2
      AC↔evidence, §3 profiles, §4 results↔measurements, §5 limits, §6 reproduce, §7
      statement); `commands.log` (132 lines, copy-paste, `LD_LIBRARY_PATH` split engine vs
      oracle, DEC-041 `;`-joins); `test-output.txt` (152 lines, raw driver transcripts);
      `artifacts/` (drivers, runs, budget, bitcmp, qwen); `patches/0007-perf-fix.patch` +
      `apply-check.txt`; `scripts/` (13 files); `hashes.txt` (88 entries).
      **Gap:** several paths the manifest §1 and the handoff §5 name are **not** in the
      bundle — `artifacts/ac1-build.txt`, `artifacts/probe-{on,off}/token-gate.txt`,
      `artifacts/envelope-*`, `artifacts/budget-*` (the directory form),
      `artifacts/ac7/kernel-share-p1024-S21.txt`, `artifacts/runs/before/**`, and
      `hashes-notes.txt`. The results they carried survive as **raw quoted lines** in
      `commands.log` and in the driver captures; nothing is invented. See A-1/A-2.
- [x] **Outputs raw; failures and skips kept verbatim.** `commands.log` keeps the failed
      first AC-7 attempt ("INVALID, recorded") with its cause (BIN_OVERRIDE assigned, not
      exported → the wrong binary) and the lesson; `test-output.txt` keeps the stale
      `tail: option used in invalid context -- 2` line from the staging script verbatim
      (harmless — every stage step reports exit 0); the un-run arms (2048 re-run, AC-7
      re-profile) are stated as limits, not as passes.
- [x] **Artifacts/hashes match the manifest.** `sha256sum -c workflow/evidence/HO-STRATA-022/hashes.txt`
      from the repo root → **88 OK, 0 FAILED**, before and after my runs; the bundle
      directory is still clean (`git status --porcelain workflow/evidence/HO-STRATA-022/` → empty).
- [x] **Environment recorded.** `manifest.md` header: Linux 7.0.0-42-generic, ROCm 10.1
      (`/opt/rocm/core-10.1`, HIP 7.16.26385, clang 24.0.0git), cmake 3.28.3, gcc 13.3.0,
      Python 3.14.10, 24 cores, RAM 91 GiB / swap 0; gfx1150 / Radeon 890M iGPU / Ryzen AI 9
      HX 370; working directories for the engine (`/home/kupipi/Documents/git/strata`) and
      the bundle (`…/gfx1150-inference`) are split. My runs agree with this host.
- [x] **No secrets.** My own scan of the bundle, the handoff and the QAQC report for
      `hf_…`, `sk-…`, `ghp_`, `AKIA…`, `BEGIN … PRIVATE KEY`, `password=`, `secret=`,
      `Bearer …` → **no hits**; the gate's own `B7-secrets no credential-shaped strings`
      is the only match.

### 1.1 AC-1 / AC-9 — the patch applies, with both tree identities (re-run by me)

Fresh worktree at `baf16363b` (the series base), the committed series patches applied in
order, then 0007:

```
0001..0006 apply exit: 0 (each)
series(0001..0006) tree: dccf5b01e460be4302fda5cc5882f54cb68f6e22
23b4ba47b tree        : dccf5b01e460be4302fda5cc5882f54cb68f6e22   → TREE IDENTITY: exact
0007 apply --check exit: 0 ; 0007 apply exit: 0
series(0001..0007) tree: f56ecd670a5ff190652b5ef48c2f567a05d7b8bd
9e12096de… tree        : f56ecd670a5ff190652b5ef48c2f567a05d7b8bd   → TREE IDENTITY: exact
files touched by 0007: src/deepseek/ds_engine.cu, ds_f32_matvec.cu, ds_f32_matvec.cuh
count outside src/deepseek/ = 0      worktree remove exit: 0
```

Both tree identities are exact and the scope check is clean, reproduced independently of
the bundle's `apply-check.txt` (which reports the same two identities).

### 1.2 AC-3 — the parity gate (the non-negotiable) — re-run by me

| Check | My run | Result |
|---|---|---|
| 512 prompt, engine r1 | `--max-new 1`, 37.106 s, exit 0 | `gen: 280` |
| 512 prompt, engine r2 | 37.244 s, exit 0 | `gen: 280` |
| determinism | `cmp` r1 vs r2 transcripts | **exit 0** |
| oracle | `/tmp/opencode/oracle_s5` | **not runnable — binary absent from the host** (A-3); the stored oracle transcript in the bundle reads `gen: 280` for both configs, and the signed HO-016 oracle reference is the same token |
| 16-token gate, engine side P1/P2/P3 | exit 0 each | P1 `8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280`; P2 `245 919 270 185 185 185 1558 1097 7 64 11 270 1780 185 300 972`; P3 `3074 11 5501 11 285 10421 13 185 549 6663 8247 418 254 8247 344 2977` — **all three lines are byte-identical to the signed HO-016 oracle reference lines** (`workflow/evidence/HO-STRATA-016/artifacts/token_parity.txt`, "Mismatches 0" for P1/P2/P3) → the **0/48** gate's substance is independently confirmed, even though the oracle binary itself could not be re-run |
| Qwen 32 IDs | `--n 32 --max-context 1024`, exit 0, 32 ids | `diff` vs `HO-STRATA-007/artifacts/generated-token-ids.txt` → **exit 0** |

### 1.3 AC-4 — one A/B decode pair (re-run by me)

`walltime_run_pinned.py` (the bundle's own copy), shipped configuration (fused **on**),
same host, same session, S6 method:

```
A1  5 prompt  1 new   3.759 s   exit 0
B1  5 prompt 64 new  31.823 s   exit 0
63 / (31.823 − 3.759) = 63 / 28.064 = 2.245 tok/s
```

Band check: coder median **2.172** · QAQC re-run **2.232** · mine **2.245** — the three
independent measurements of the same configuration agree to ≈3.4 %; my pair sits just
above the 2.1–2.2 band and QAQC's just above it as well, i.e. the band was an estimate of
run variance, not a hard limit. The claim `2.37×` (2.172 / 0.915) is **conservative**
against my own pair (2.245 / 0.915 = 2.45×).

### 1.4 AC-5 — bit-identity of the fused path (re-run by me)

Same binary, `STRATA_DS_FUSED=0` vs unset, 16 tokens, full logits + all layer dumps:

```
cmp logits: exit 0   a5f06c6afb3394253b64caa75101d68d74e777f2ea7009cfab19b79727406518  (both)
cmp layers: exit 0   06b96b600d60f9181b942a72719bf9b573c137791e0fc19e50f3b6684bf233c1  (both)
gen lines: identical (off and on)
```

**Byte-identical digests, exactly the values recorded in the bundle** (`a5f06c6a…` /
`06b96b60…`). This is value-level parity through all 28 layers, not argmax stability.
I also read the diff: `k_ds_fused_matvec` is **one thread per output row**; `ds_row_dot`
accumulates `sum += w * x[i]` over `i = 0..n_in-1` in ascending index order on a single
lane, with the per-element decode expressions transcribed verbatim from
`group32<TYPE>` (`src/kernels/cuda/dequant_bf16.cu`) — the same header-once-per-32-group
structure the separate dequant pass uses. **No reassociation**: the accumulation chain is
identical to `k_f32_matvec`'s, only the source of `w` moves from the global scratch to an
inline, bit-identical decode. The fallback for non-{6,8,12,14} types is intact
(`ds_fused_supported`), and the two-pass path is still reachable in the same binary
(`STRATA_DS_FUSED=0`).

### 1.5 AC-2 — the call-site budget (raw artifacts read, not summarised)

`artifacts/budget/off-kernel-stats.csv` vs `on-kernel-stats.csv` (rocprofv3 kernel stats,
16-token trace, raw):

| Kernel | off (A-only) | on (A+B) |
|---|---|---|
| `k_f32_matvec` | **14 905 calls** | **583 calls** |
| `dequant_kernel<12>` (Q4_K) | **10 354 calls** | **22 calls** (residual one-off load-time calls) |
| `dequant_kernel<14>` (Q6_K) | 569 | 2 |
| `dequant_q8_0_kernel` | 1 660 | 1 |
| `dequant_kernel<6>` (Q5_0) | 1 765 | 1 |
| `k_ds_fused_matvec<12>` | — | 10 332 |

The per-token LM-head dequant class is gone; the residual 22/2/1/1 calls are the
load-time one-off. The manifest's wording was corrected at `115f0cc` from "10,354 → 0"
to "10,354 → 22" — the current text matches the raw CSV, and QAQC's finding #1 is
therefore closed. Code review confirms Step A: `load_model()` dequantises `output.weight`
**once** with the same whole-tensor `D::dequant_to_f32` call the per-token path used,
frees the quantised copy, flips `ggml_type` to 0, and `matvec()` then takes the unchanged
`f32_matvec_raw` branch — bit-exact by construction, with a `cudaDeviceSynchronize()`
before the free (correct for the legacy default stream).

### 1.6 AC-7 — the attention re-measure (F-6)

`k_mha_decode` = 6.253 s = **0.96 % of wall** at 1024 on the pinned S21 baseline
(`32ca569e…`), 28 700 calls, avg 0.218 ms — **not** HO-020's 54.6 %; dispatch counts
identical to HO-020's p1024 run, so the workload shape matches and only the kernel time
changed. The claim is "recorded, no claim" (AC-7 says so explicitly), and the number is
consistent with the bundle's own 16-token budget CSVs, where `k_mha_decode` is 0.06–0.14 %
of wall. **Gap:** the raw `p1024_kernel_stats.csv` behind this number is not in the bundle
(A-1); the figure survives as a raw quoted line in `commands.log` plus the driver capture
(`wall_s=648.460`, argv, exit 0). I did not re-run the AC-7 profile (it costs ~11 min of
GPU on the baseline binary, which is no longer present) — it is a record, not a claim, so
the substitution is acceptable; the architect should keep the number visible as such.

### 1.7 AC-8 — the evidence gate, fixed point (re-run by me)

`python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-022 --strict` →
**exit 0**, `RESULT: PASS (97 checks, 0 warnings)`; `cmp` against the committed
`artifacts/check_bundle.txt` → **exit 0**. The fixed point is real, not a stale artifact,
and the bundle still verifies 88/88 hashes after all my runs.

## 2. Claim and scope audit

- [x] **Every claim cites a command and an output.** The manifest §2 maps each AC to
      command numbers → artifact file; `commands.log` carries cwd, env and exit codes; my
      own re-runs in §1 are the independent copy of the same mapping. The two perf ratios
      cite raw walls (bundle `runs.tsv` for the after side; `commands.log` for the before
      side) and the raw kernel-stats CSVs.
- [x] **One profile per claim.** Profile **P-DS** (gfx1150 / Radeon 890M / Ryzen AI 9
      HX 370 / ROCm 10.1 / DeepSeek-MoE-16B-base Q4_K_M `f00ecd83…` / greedy /
      `--max-context 4096` clamp / block-0 assertion on / engine `32ca569e…` before →
      `de2d7744…` after) and **P-QW** (same host, Qwen3.6-35B-A3B Q4_K_XL, HO-007 command)
      are named in the manifest §3, and no claim is transferred to another quant, family,
      context length or hardware. The measured points are 5, 512, 1024 and 2048.
- [x] **Scope matches the handoff; no silent expansion.** 3 files, all `src/deepseek/**`,
      +213/−3; no CMake change and no new dependency (the fused code was folded into the
      existing `ds_f32_matvec.cu` precisely to avoid touching the source enumeration);
      `src/core/**`, `src/program/**` untouched, so the "stop and raise a deviation"
      clause was correctly never triggered; **no `DR-HO-STRATA-022-*` exists and none was
      needed**.
- [x] **Guard rails respected.** (i) Only `src/deepseek/**` touched ✓; (ii) the fused path
      preserves the serial accumulation order — verified by code reading **and** by
      byte-identical logits/layers ✓ (a reassociation that broke the 0/48 gate would be a
      failure, and it did not); (iii) `build-hip/` was **not** rebuilt — digest unchanged
      before, during and after every run ✓; (iv) evidence staged to `/tmp`
      (DEC-055) — the bundle was written only at commit time ✓; (v) no performance claim
      beyond the measured profile and **no 2–3× promise** ✓ (manifest §3 says so in
      words, and the only "3×" strings in the bundle are the ratio arithmetic); (vi)
      **S21 C-2 carried** — see A-4.
- [x] **Rework history closed or named.** None: first pass. QAQC returned **PASS**
      (2026-12-13, 2 minor + 2 info, none blocking); no `RW-HO-STRATA-022-*` exists and
      none is needed.

### 2.1 The claim judgement I was asked to make

| Claim | Verdict | Basis |
|---|---|---|
| **2.37× decode** (2.172 vs 0.915) | **Supported, conservative** | Recomputed from the raw walls myself: before pairs 1.085/0.915/0.881 → median **0.915**; A+B pairs 2.171/2.185/2.172 → median **2.172**; 2.172/0.915 = **2.373** (2.374 from the unrounded pair medians) (claim 2.37×). A+B vs A-only = 2.172/1.018 = **2.134** (claim 2.13×). My own re-run pair gives 2.245 tok/s (2.45× vs 0.915) — i.e. the published figure is at the low end, not the high end. AC-4's floor (≥1.10×) is met by a wide margin. |
| **7.7× prompt** (13.11 vs 1.704) | **Supported, correctly scoped** | Slopes recomputed from raw walls: before 1536/(1197.952−319.171) = **1.748**; A-only 1536/(1202.020−300.650) = **1.704**; A+B 1536/(153.620−36.410) = **13.105**; 13.105/1.704 = **7.69×** (claim "7.7× **A-only**"). The manifest names the comparison basis explicitly; against the *before* arm it is 7.50×. Both are stated in the bundle, so no reader is misled. |
| **No 2–3× promise** | **Honoured** | Manifest §3: "no perf claim beyond this measured profile; **no promise of 2–3×**"; handoff §2 keeps "a promise of 2–3×" out of scope. DEC-057's *plan* figure (B floor 1.49×, plausible 2–3×) is the architect's projection; the delivered 2.13× (B over A) sits above the floor and inside the projected band, which is a measurement, not a promise. |
| **The 2048 arms are measured points** | **Correctly bounded** | The after-side `p2048` runs are in the bundle (A-only 1202.020 s, A+B 153.620 s) and the before-side wall is quoted raw in `commands.log` (1197.952 s); they are used only to form the 512→2048 slope. No context beyond the measured points is claimed, and the 2048 arms were **not** re-run by QAQC or by me — disclosed as such in the QAQC report and here. |
| **Residual 839 MB `weight_scratch`** | **Disclosed, no claim** | `ds_engine.cu:381–386` still allocates `max_2d * 4` = 2048 × 102400 × 4 = **838 860 800 B (800 MiB / 839 MB)**, sized for the old head dequant that no longer happens; manifest §5 says it "REMAINS allocated … was NOT done here (no claim either way)". Verified in the source and in the envelope (peak GTT 15 790 MB, both configs). A-5. |
| **S21 C-2 (`red[256]`)** | **Carried, not fixed** | `src/deepseek/ds_kernels.cu` (which holds `__shared__ float red[256];` at line 56, coupled to the launch's `blockDim.x = 256`) is **untouched** by this diff. The new fused kernel has no cross-thread reduction (one thread owns a row) and does not extend the coupling; its 256-thread geometry mirrors `f32_matvec_raw` and is independent of `red[]`. The handoff §6 lists the carry, as HO-021's approval required. A-4. |

## 3. Findings

| # | Severity | Finding | Evidence | Required action | Owner |
|---|---|---|---|---|---|
| **A-1** | Minor (evidence coverage) | The manifest §1 and the handoff §5 name output paths that are **not in the bundle**: `artifacts/ac1-build.txt`, `artifacts/probe-{on,off}/token-gate.txt`, `artifacts/envelope-*`, `artifacts/budget-*` (directory form), `artifacts/ac7/kernel-share-p1024-S21.txt` and `hashes-notes.txt`. The underlying results survive as **raw quoted lines** in `commands.log` and in the driver captures (build exit 0 + binary digests, `TOKEN GATE: PASS (0/48)`, `gate_check exit: 0`, `samples=… peak_USED_GTT_MB=15790`, `k_mha_decode 6.253 s = 0.96 %wall`), so nothing is fabricated — but a reader following the manifest's own map will look for files that do not exist. | `manifest.md` §1 rows 2, 3, 4, 6; handoff §5; `test-output.txt` (driver captures); `workflow/evidence/HO-STRATA-022/` file list | **None for this handoff** (no claim is unsupported; the bundle verifies 97/0 and 88/88). **Forward-looking:** either store the named files or point the manifest at the driver captures that actually hold the lines. The absent `hashes-notes.txt` is harmless here because every hashed file is an immutable committed artifact — I re-verified 88/88 — but the handoff named it. | Architect (final record) / coder (next bundle) |
| **A-2** | Minor (denominator re-runnability) | The **before** arm of the perf claim exists only as quoted walls in `commands.log` (`:57–63`, `:98–100`); the before-side transcripts (`artifacts/runs/before/**`) are absent, and the pinned baseline binary (`strata-before-32ca569e`, digest `32ca569e…`) is neither in the bundle nor on the host. A third party therefore **cannot re-derive the 0.915 tok/s / 1.748 tok/s denominator** — only read it. Mitigating: the raw pair walls are quoted, the baseline digest is pinned, host and method are the same, and the claim is **conservative** (using the before arm's own worst pair 0.881 would give 2.42×; my own after-pair gives 2.45×). | `commands.log` `:57–63`, `:98–100`; `manifest.md` §4; `find … -name 'runs/before'` → absent | **None for this handoff.** **Forward-looking:** keep the before-queue raw transcripts (and the baseline binary or its build recipe) in the bundle when a before/after ratio is published. | Architect (final record) / coder (next bundle) |
| **A-3** | Minor (host state) | The oracle binary `/tmp/opencode/oracle_s5` (digest `a9575ffd…`) is **no longer on the host** — `/tmp/opencode` was emptied between the sessions — so the oracle half of the 0/48 gate and the 512 oracle comparison cannot be re-run live by anyone. The oracle's reference outputs survive in the signed HO-016 artifact and in the bundle's `oracle_p512.txt` (`gen: 280`, both configs), and my engine re-run reproduces **48/48** of those reference tokens, so the gate's substance is independently confirmed. | `ls /tmp/opencode` → empty; `artifacts/runs/after-*/oracle_p512.txt`; `workflow/evidence/HO-STRATA-016/artifacts/token_parity.txt` | **None for this handoff.** **Forward-looking:** regenerate the oracle per handoff §3 and record its digest, or copy the oracle artifact into the bundle, when the oracle is part of the gate. | Architect (final record) / coder (next bundle) |
| **A-4** | Info (carry, correctly discharged) | S21's **C-2** — `red[256]` (`ds_kernels.cu:56`) coupled to the launch's `blockDim.x = 256` — is **carried, not fixed**, as the handoff required. `ds_kernels.cu` is untouched by this diff; the new fused kernel is one-thread-per-row with no cross-thread reduction, and its 256-thread geometry mirrors `f32_matvec_raw` rather than coupling to `red[]`. No new coupling was introduced and no block size was changed. | `git diff --stat 23b4ba47b 9e12096de -- src/deepseek/ds_kernels.cu` → empty; `ds_f32_matvec.cu:354` (`threads = 256; // mirrors f32_matvec_raw`); handoff §6 | None. Keep C-2 visible in the final record and in the next DeepSeek work package that touches `k_mha_decode`. | Architect (final record) |
| **A-5** | Info (disclosed residual) | The `weight_scratch` allocation stays at the head's size (`max_2d * 4` = 838 860 800 B ≈ 839 MB) although the head no longer uses it — a dead allocation. Disclosed in manifest §5 with no claim either way; shrinking it is a separate, measurable follow-up. Envelope: peak GTT 15 790 MB (both configs), VmHWM 10.4–10.9 GiB, no OOM/reset seen in the current `dmesg` (1330 lines, 0 OOM/GPU-reset matches). | `ds_engine.cu:381–386`; manifest §5; `artifacts/drivers/after-*-driver.txt` (`peak_USED_GTT_MB=15790`) | None — explicitly out of scope and unclaimed. The architect should keep it in the final record so the 15.8 GB GTT figure is read with its cause. | Architect (final record) |
| **A-6** | Info (process — architect-completed packaging) | The coder session hit its **step cap** and the token plan was exhausted (DEC-058); the **architect completed the final packaging** (harvest, manifest, hashes, gate) after that. So the bundle's *assembly* is architect-authored while the *measurements* are the coder's, and the architect is also the final approver. This is disclosed in the handoff §13 (the honest form of it) and in the manifest. Counterweight, and it is a real one: **QAQC re-ran the acceptance independently** (free seat) and **I re-ran it again** (§1.1–§1.7) from the pinned trees — the architect's own packaging is not the evidence for its own sign-off. | handoff §13 (`2026-12-13 Coder: CODER_DONE … the architect completed the final packaging`); DEC-058; my §1 re-runs | None for the verdict; record it. The architect should not treat its own packaging step as a second review. | Architect (sign-off) |
| **A-7** | Minor (handoff form) | The handoff's §9 **Definition of Done checkboxes are all unchecked** although the state is `CODER_DONE` (the §13 record enumerates the results instead); §12's task map still shows this handoff as `READY`; `STATUS.md` still pins the workflow branch at the `8d71f7f` (CODER_DONE) commit. Formality/staleness, not substance. I did not modify the handoff, `STATUS.md` or `DECISIONS.md` (not the auditor's to edit). | `workflow/handoffs/HO-STRATA-022.md` §9, §12; `workflow/STATUS.md:28` | Cosmetic; the architect updates `STATUS.md` at sign-off and may tick the DoD boxes when it records the approval. | Architect (sign-off) |
| **A-8** | Info (documentation drift, outside scope) | `workflow/MODEL_POLICY.md` §3 still carries its trailing "Status: APPLIED (2026-11-29)" paragraph naming the old seats (auditor `alibaba-token-plan/qwen4-max`) while the table and DEC-059 carry the current ones (auditor `opencode-go/minimax-m3.1-flash`). Not a HO-022 defect; noted so the seat record is read from the table + DECISIONS, not from the stale paragraph. | `workflow/MODEL_POLICY.md` §3; DEC-058/059 | None here; the architect may refresh the paragraph when it next edits the file. | Architect (housekeeping) |

**No blocking or major finding.** No criterion failed, so **no rework handoff is issued**:
`workflow/handoffs/RW-HO-STRATA-022-1.md` is **not** created.

## 4. Verdict

**PASS.** HO-STRATA-022 is a correct, well-scoped, well-evidenced performance fix, and the
evidence supports the claims.

- Step A is **bit-exact by construction** and **demonstrated**: the LM head is dequantised
  once at load into a resident f32 buffer (800 MiB), the per-token dequant class is gone
  (`k_f32_matvec` 14 905 → 583 calls; `dequant_kernel<12>` 10 354 → 22 one-off load-time
  calls), and the shipped configuration reproduces the reference tokens exactly.
- Step B is **order-preserving and bit-identical**: my own dump pair (fused off vs on,
  same binary) gives `cmp` exit 0 on the full logits **and** all layer dumps, with digests
  `a5f06c6a…` / `06b96b60…` — identical to the bundle's — and identical `gen:` lines.
- The **parity gate holds**: 512 → 280 == 280 with `cmp` 0 between the two runs (mine), and
  the 16-token gate's three prompts reproduce the signed oracle reference lines 48/48
  (mine), with the Qwen 32 IDs `diff`-identical to HO-007 (mine).
- The **claims are arithmetic-correct and conservative**: 2.37× decode (2.373 recomputed
  from the published medians, 2.374 from the raw pairs)
  and 7.7× prompt (7.69 recomputed, against the named A-only basis), both inside one
  measured profile (P-DS), with **no 2–3× promise** and no transfer to other quants,
  families, contexts or hardware.
- The **scope and guard rails held**: 3 files under `src/deepseek/**`, +213/−3, no new
  dependency, no CMake change, `build-hip` untouched (`d58ee239…` before, during, after),
  staging to `/tmp` (DEC-055), no secrets, `check_bundle --strict` **97/0** at a
  `cmp`-verified fixed point, 88/88 hashes OK, `git status` clean.

**Conditions for the sign-off (all non-blocking, none of them a rework):**

- **C-1 — the seat caveat (DEC-058/059).** The coder ran on the exhausted
  `alibaba-token-plan/qwen3.8-flash` seat; QAQC ran on the DEC-058 **temporary free** seat
  `opencode/nemotron-3.5-super-vl-free`; the auditor (this report) runs on DEC-059's
  `opencode-go/minimax-m3.1-flash`. The free-seat reviews are unproven in quality by
  DEC-058's own admission; the counterweight is that **the architect verifies the evidence
  and signs**, and that both the QAQC and this audit re-ran the acceptance independently
  (§1). The architect should record the seat caveat in the sign-off, and restore the
  token-plan seats after 2026-12-27 if the owner wishes.
- **C-2 — the residual scratch.** The `weight_scratch` allocation (839 MB / 800 MiB) stays
  at the head's size although the head is now resident; the peak GTT figure (15 790 MB)
  must be read with that cause. Disclosed, unclaimed, and shrinking it is a separate
  measurable follow-up (A-5).
- **C-3 — the S21 C-2 carry.** The `red[256]` ↔ `blockDim.x = 256` coupling is **carried**,
  not fixed: `ds_kernels.cu` is untouched here. It must stay visible in the final record
  and in the next DeepSeek work package that reworks `k_mha_decode` (A-4).
- **C-4 — the architect-completed packaging.** The architect finished the harvest,
  manifest, hashes and gate after the coder's step cap / quota exhaustion, so the bundle's
  assembly and its sign-off sit with the same role (A-6). The architect must not treat
  that packaging as a second review; the independent re-runs (QAQC's and mine) are the
  counterweight, and this audit does not final-approve.
- **C-5 — the evidence-coverage gaps.** The before-queue raw artifacts, the oracle binary
  (or its artifact), the AC-7 kernel-stats CSV, the token-gate transcripts and
  `hashes-notes.txt` are named by the handoff/manifest but are not in the bundle; their
  results survive as raw quoted lines in `commands.log` (A-1, A-2, A-3). No claim is
  unsupported today, but the next bundle should store the named files.

**State transition: `AUDIT_REVIEW` → `ARCHITECT_APPROVAL`.**
This report and `workflow/evidence/HO-STRATA-022/` are the record.

**`AUDITOR_TO_ARCHITECT`** — the architect reviews the criteria, the evidence and this
audit, then signs `templates/ARCHITECT_APPROVAL.md`. The auditor does not final-approve
and does not merge.

## 5. Owner-task oversight

Not applicable — HO-STRATA-022 is an architect-issued work package (HO-020 diagnosis →
HO-021 attention fix → this performance fix), not an owner task. The owner-level record
lives in `OT-STRATA-001`/`OT-STRATA-002` and DEC-057 (which set the target and the
parity-gate floor this handoff meets); no `OT-*` record is changed by this audit.

## 6. Statement

I did not modify code, tests, docs or configuration. **This report is the only artifact I
wrote.** I left the handoff, `STATUS.md`, `DECISIONS.md`, the evidence bundle and the QAQC
report untouched; the Strata tree is clean at `9e12096de…` and the workflow tree is clean
apart from this untracked report.

My scratch is under `/tmp/opencode/AUDIT-HO-STRATA-022/` (the A/B pair, the two 512 runs,
the three 16-token gate runs, the Qwen run, the off/on dump pair, the fresh
`check_bundle` run, the apply-check replication) — scratch, not repo state. The one
apply-check worktree I created (`/tmp/opencode/AUDIT-HO-STRATA-022/apply-check`) was
removed (`worktree remove exit: 0`); the two pre-existing prunable worktrees from the
earlier HO-019 / s4b apply-checks were left exactly as they were found.

The report is deliberately **left uncommitted in the working tree** on
`wp/strata-022-perf-fix`, so that the branch pin I audited (`115f0cc`) stays exact; the
architect should commit it with the approval at merge.

Model: `opencode-go/minimax-m3.1-flash` (auditor, DEC-059 seat). Architect
`opencode-go/deepseek-v4.1-flash`, coder `alibaba-token-plan/qwen3.8-flash` (exhausted
seat), QAQC `opencode/nemotron-3.5-super-vl-free` (DEC-058 free seat) — different base
models, per DEC-006; `check_model_policy.py --strict` → PASS.
