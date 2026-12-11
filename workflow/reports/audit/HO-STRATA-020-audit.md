# Audit report — HO-STRATA-020

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-020 — DeepSeek performance diagnosis (find the 0.88 tok/s hotspot) · type `ARCHITECT_TO_CODER` · **diagnosis only, no source change** |
| **Reviewer** | Auditor (`opencode-go/minimax-m3.1-flash`) |
| **Date (UTC)** | 2026-12-11 |
| **Verdict** | **PASS** — `AUDITOR_TO_ARCHITECT` (4 non-blocking conditions, §4) |
| **Evidence reviewed** | `workflow/evidence/HO-STRATA-020/` @ workflow `wp/strata-020-perf-diagnosis`, coder HEAD **`3f52c8c`**, QAQC report **`6ab9fbd`** on top |
| **QAQC report** | `workflow/reports/qaqc/HO-STRATA-020-qaqc.md` (PASS, 2026-12-10, `alibaba-token-plan/glm-5.3`) |
| **Rework** | **none** — `RW-HO-STRATA-020-1.md` is *not* created: no acceptance criterion failed and no artifact is missing |

## 0. Pins audited (re-verified by me, not taken on trust)

| Pin | Value | My verification |
|---|---|---|
| Workflow branch / HEAD | `wp/strata-020-perf-diagnosis` @ `6ab9fbd0723a…` (QAQC commit); coder HEAD `3f52c8cb064f…` = its parent | `git rev-parse HEAD` → `6ab9fbd`; `git log` → `6ab9fbd` ← `3f52c8c` ← `4e436c4` ← … ← `223316c` (CODER_DONE) |
| Workflow base | `main` @ `f02fe95a6fcd…` | `git merge-base main HEAD` → `f02fe95a6fcd437399824932996121f962b4bd8d` = the handoff §11 base |
| Workflow tree | clean | `git status --porcelain -uall` → empty |
| Handoff blob (contract) | `bda8f0b7801f…` | sha256 of the blob at `223316c` **and** at `3f52c8c` → **identical** → the contract has not changed since CODER_DONE |
| Strata pin (profiled tree) | `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3` | sha256 of the blob at the pin, for all 6 Strata files → **all 11 commit pins byte-exact** (see §1) |
| Engine binary (profiled) | `build-deepseek/strata` = `3a763ad6bc8b…` | pinned by digest in `hashes-notes.txt`; the bundle's runs used this build (`artifacts/ac1-pins.txt`, mtime Nov 30 22:32) |
| Signed control | `build-hip/strata` = `d58ee2398596…` | **live today = `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858`** — control intact, never rebuilt |
| Pack | `f00ecd83d2fc…` | recorded in `hashes-notes.txt` as the HF blob name; not re-downloaded |

**Post-CODER_DONE tree movement (expected, attributed):** the live Strata tree is
now `strata-021-attn-scores` @ `23b4ba47` (HO-021's `scores[256]` fix) and
`build-deepseek/strata` is now `32ca569e97e5…` (mtime Dec 9 20:25) — HO-021's
rebuild. HO-020's own pins are proven by the **committed** artifacts
(`ac1-pins.txt`, `ac6-tree-clean.txt`) plus the 11 re-verified commit pins, not by
the live tree. `git diff --stat 20bd0c5b1` today shows exactly HO-021's three
files (`ds_engine.cu`, `ds_kernels.cu`, `ds_kernels.cuh`) — **no HO-020 change**,
because HO-020 made none. See §3 finding 7.

## 1. Evidence verification

- [x] **Manifest complete; commands reproducible.** `manifest.md` §1 lists 20
      commands with cwd, exit code and output artifact; `commands.log` repeats
      each with its cwd, env and exit code, including the two failed rocprofv3
      launch forms and the bad-pin trap caught during assembly
      (`commands.log:141-145`). Every derived table is stdout of a **committed**
      script run against a **committed or digest-pinned** trace.
- [x] **Outputs raw; failures and skips kept verbatim.** `perf-denied.txt` is the
      raw perf output; `gdb-attempt.txt` records all four gdb mechanisms failing
      with their raw errors; `amd-smi metric -m` failure, the two bad rocprofv3
      invocations and the exit-143 teardown are kept, not paraphrased.
- [x] **Artifacts/hashes match the manifest.** `sha256sum -c hashes.txt` →
      **68/68 OK** (68 lines covering all 68 bundle files except `hashes.txt`
      itself); `git status` clean; the three committed `.gz` traces decompress to
      `4101f4da…`, `b8b12978…`, `217dc180…` — matching `hashes-notes.txt`; the
      499 MB p1024 trace is present at its pinned digest `d754ca629d04…`.
- [x] **Environment recorded.** `artifacts/env.txt`: OS (Linux Mint 22.3),
      kernel 7.0.0-42-generic, ROCm 10.1 / `/opt/rocm/core-10.1`,
      amd-smi 27.1.0, rocprofv3 1.4.1, perf 7.0.14 (unusable), gdb 15.1,
      gcc 13.3.0, Python 3.14.10, 24 CPU / 92 GiB / swap 0, plus the
      `LD_LIBRARY_PATH` and the `perf_event_paranoid`/`ptrace_scope` state.
- [x] **No secrets.** Independent scan of the bundle: the only absolute paths are
      `/home/kupipi/…`; the only credential-shaped matches are the perf/sudo
      denial text itself. `check_bundle` B7 PASS.

### 1.1 Independent re-derivations (committed scripts, pinned traces — no engine re-run)

| Command (from the repo root) | Result | Artifact |
|---|---|---|
| `python3 …/scripts/analyze_trace.py <(gunzip -c artifacts/rocp-gpu16/kernel_trace.csv.gz) <(gunzip -c artifacts/rocp-gpu16/hip_api_trace.csv.gz) 23.882` | **byte-identical** to `artifacts/rocprof-summary.txt` | 46 725 dispatches · kernel **sum = union = 20.770 s** (⇒ **zero overlap**) · **busy 87.0 % / idle 13.0 %** of wall · `k_f32_matvec` **12.567 s = 52.6 %** · dequant-to-f32 **7.900 s = 33.1 %** · `hipStreamSynchronize` 20.272 s = **84.9 %**, 609 calls · `hipLaunchKernel` 0.472 s = **2.0 %**, 41 927 calls @ 11.3 µs |
| `python3 …/scripts/call_site_budget.py <(gunzip -c …kernel_trace.csv.gz) 5 16 23.882` | **byte-identical** to `artifacts/call-site-budget.txt` | **20 OK / 0 BAD**; LM head **492.6 ms per generated token** (146.8 Q6_K dequant + 345.8 GEMV) = **43.4 %** of 1.135 s/token; attention 0.6 % of wall at decode context |
| `python3 …/scripts/per_position.py /tmp/opencode/HO-STRATA-020/gpu1024/rocp/p1024_kernel_trace.csv 28 2048` (digest `d754ca62…` verified live; **not re-downloaded**) | **byte-identical** to `artifacts/per-position-p1024.txt` | **knee n_kv ≈ 497**; **26.17 µs**/element (1..496) → **66.87 µs** (537..1025); **2.56× step**; K+V footprint at the knee 8.14 MB; floor 0.680 s/pos |
| same script on the committed p128 trace | **byte-identical** to `artifacts/per-position-p128.txt` | no knee below the knee (24.49 µs flat) — consistent |
| `python3 …/scripts/cpu_summary.py artifacts/amd-smi-samples.txt artifacts/runs/cpu64.proc-ticks.tsv 78.331 69` | **byte-identical** to `artifacts/cpu64-summary.txt` | 1.014 cores (1.000 user + 0.015 system, 98.5 % user); main thread on-CPU 98.8 %; wait 0.013 s; GTT 14 966 MB mean / 15 174 MB max; swap 0 |
| `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-020 --strict` | exit 0, **PASS (88 checks, 0 warnings)**, **byte-identical** to `artifacts/check_bundle.txt` | fixed point holds at HEAD |
| independent reconstruction of `test-output.txt` (same separators, same `cat` order, artifacts read byte-wise) | **byte-identical except the two run-specific header lines** (UTC stamp, repo short SHA) | confirms "no number entered by transcription" |

**11 commit pins re-verified byte-exactly** (`git show <commit>:<path> | sha256sum`):
`bda8f0b7…` handoff @`223316c` · `f81e51da…` `check_bundle.py` · `a33db569…`
HO-017 approval · `93e24b05…` `gate_check.py` · `c16b106b…` `walltime_run.py` ·
`58a7aab6…` `ds_engine.cu` · `23cfdcd6…` `ds_f32_matvec.cu` · `c4339e6a…`
`ds_kernels.cu` · `496e461e…` `dequant_bf16.cu` · `89f18493…` `native_mmvq.hpp` ·
`ff27165b…` `q36_engine.cu` — **all at `20bd0c5b1`**, exactly as recorded.

**S6 baseline of record cross-checked:** the pinned
`HO-STRATA-017-APPROVAL.md` (`a33db569…`) contains the quoted figures —
**0.882 / 0.893 / 0.884 → median 0.88 tok/s**, **428.671 s / 5609.398 s →
0.30 tok/s slope**, "superlinear 0.84 → 2.74 s/position", peak GTT "order 15 GB",
`VmHWM` 10.36 GiB. The ~20× Qwen ratio is **quoted**, not re-measured — correct.

### 1.2 The `perf` denial (AC-2) — verified, including that nothing was substituted

- `artifacts/perf-denied.txt` is **verbatim**: *"Access to performance monitoring
  and observability operations is limited"*, *"perf_event_paranoid setting is 4"*,
  *"Failure to open any events for recording"*, exit **255**; `perf stat` exit 1;
  `sudo -n true` → *"a password is required"*, exit 1.
- **The sysctl is untouched.** Live `/proc/sys/kernel/perf_event_paranoid` = **4**
  and `sysctl kernel.perf_event_paranoid` = **4** — unchanged from the capture.
- **No IPC / cycles / cache-miss number exists anywhere.** My scan of the whole
  bundle returns only (a) the perf denial text itself and (b) the manifest's
  explicit statement that those counters do not exist. The three **decompressed**
  traces contain **zero** `cycles` / `ipc` / `cache-miss` strings (the raw `.gz`
  binary hits are compressed-byte coincidences). The substitute is the
  §6-authorised set only: `/proc` tick accounting + `amd-smi metric` +
  `rocprofv3 --hip-trace` + `ltrace` + `strace` — all named, all reproducible.
- **No gdb-derived number** (`artifacts/gdb-attempt.txt` keeps the four failures
  raw), **no cache size named**, **no `n_kv > 1024` traced** — the 2048 figure is
  labelled a model.

### 1.3 Code-path claims re-read at the pinned commit `20bd0c5b1`

I read the sources at the **pinned** commit (not the live tree, which has moved):

| Claim | Verified at `20bd0c5b1` |
|---|---|
| routed experts **one at a time, no grouped GEMM** | `ds_engine.cu:502-518` — `for (k = 0; k < 6; ++k)`, per-expert `matvec_slice` on the 3-D tensor (`ffn_gate_exps[NF,FF,NE]`), each expert's own `swiglu` + `k_axpy` |
| **dequant-to-f32 scratch, per call** | `ds_engine.cu:151` (`matvec`) and `:161` (`matvec_slice`) → `D::dequant_to_f32(..., scratch, stream)` into the single shared `b.weight_scratch`, then `f32_matvec_raw` |
| attention **serial, `<<<1,16>>>`** | `ds_engine.cu:392-393` `D::k_mha_decode<<<1, n_head, …>>>` with `n_head = 16`; `ds_kernels.cu:31-66` — one thread per head (`h = blockIdx.x*blockDim.x+threadIdx.x`), serial `n_kv` score loop `:40-47` and P·V loop `:58-65`, `float scores[256]` at `:37` |
| **no batching** | `ds_engine.cu:948-983` — one position per iteration for prompt **and** generation (`run_block(..., pos, pos+1, …)`), LM head gated at `:985` |
| `native_mmvq.hpp:11` **unused** | `ds_engine.cu:11` includes it; the **only** `mmvq` hit under `src/deepseek/**` at the pin is that `#include` — never called |
| **no expert cache / graphs / batching** | `ds_engine.cu:2` says so; an independent grep at the pin finds only that comment (no `expert_cache`, `peer_experts`, `cudaGraph`, `batch` symbol) |

## 2. Claim and scope audit

- [x] **Every claim cites a command and an output.** `code-path.md` and
      `hypotheses.md` tag each statement **[S]** (file:line) / **[M]** (measured)
      / **[I]** (inference, with the confirming measurement named); the four
      numbers I re-derived independently (§1.1) are the ones the report leads on.
      *(Four derived-narrative slips are recorded as findings 1, 2 and 8 — they
      are citation mismatches inside the narrative, not missing artifacts.)*
- [x] **One profile per claim.** Single named profile **P-DS-HO20** (gfx1150 /
      890M / ROCm 10.1 / Q4_K_M `f00ecd83…` / greedy / `--max-context 4096` /
      prompts ≤ 1024 positions / engine `3a763ad6…` / Strata `20bd0c5b1`). No
      cross-profile transfer; the ~20× Qwen ratio is explicitly S6's number.
- [x] **Scope matches the handoff; no silent expansion.** The workflow diff
      `f02fe95..6ab9fbd` = **72 files**: 69 in `workflow/evidence/HO-STRATA-020/`,
      the handoff, one `STATUS.md` row, and the QAQC report. **No `src/**`, no
      rebuild, no engine change** — `git diff --stat 20bd0c5b1` was empty at
      close-out (`ac6-tree-clean.txt`) and `build-hip/strata` is still
      `d58ee239…` live. The Strata tree was **read-only** throughout.
- [x] **Guard rails respected.** No source change; `build-hip/` not rebuilt;
      `perf`/`rocprofv3` permission failures recorded instead of worked around;
      **no sysctl change**; no `LD_PRELOAD` interposer; no symbol build; no
      deviation needed; no fix implemented; no performance claim beyond the
      measured profile; no secrets.
- [x] **Rework history closed or named.** No rework on this handoff; the bundle
      records the one adjacent correctness observation (`scores[256]`) as
      **recorded, not characterised** — correctly out of scope per §2, and
      explicitly referred to the architect (finding 7).

### 2.1 Judgement on the diagnosis

**Is the hotspot supported?** Yes, on every limb, and I re-derived it rather than
reading it:

- **GPU-bound, not CPU-bound.** GPU kernel time = **87.0 %** of wall with
  **sum = union = 20.770 s** ⇒ **zero overlap** (one serial stream); the host
  core is *saturated but spinning inside `hipStreamSynchronize`* (**84.9 %** of
  wall) while **all** syscalls take **3.5 %** (0.821 s of 23.429 s) and the host
  arithmetic loops are 64/64/2048/102 400 elements per position. The verdict
  "GPU-bound, on kernels that are slow because of their shape and traffic, not
  because of the host code" follows from the measurements, not from an
  assumption.
- **LM head = 43.4 % of every generated token.** 146.8 ms Q6_K dequant +
  345.8 ms f32 GEMV = **492.6 ms**, machine-checked by the **20 OK / 0 BAD**
  dispatch-shape ↔ call-site mapping (counts equal `max_new` exactly → the
  generated-token gate at `:985`). 492.6 / 1135 = 43.4 %. Correct, and it is
  correctly invisible in the prompt-rate numbers.
- **Attention is serial.** `<<<1,16>>>` = 1 wavefront on 1 of the 16 CUs this
  agent exposes; 0.6 % of wall at decode context, **54.6 %** of the 1543.089 s
  p1024 wall; per-KV-element cost steps **26.17 → 66.87 µs (2.56×)** at
  **n_kv ≈ 497**, which is the measured explanation of S6's superlinear prompt
  rate. The two-regime model (floor 0.680 s/pos) predicts S6's 512/2048 prompt
  rates at **+5.9 % / −7.6 %** while a linear-only model misses 2048 by **−48 %**.
- **Zero overlap** is the load-bearing observation for the whole diagnosis and it
  is measured (sum of kernel durations == union of busy intervals), not asserted.

**Are the hypotheses honest?** Yes. Five ranked hypotheses (H1–H5) plus **six
refuted** candidates (SSD/paging, DRAM saturation, launch overhead, host-side
math, clock/power throttling, the 4096 clamp). Every gain is a **⟶projected**
projection from a measured share with its assumption named: H1 step A **1.15×**
(floor = the 146.8 ms it removes, bit-exact), H1 step B **≥1.49×** (floor = the
33.1 % dequant class removed) with "2–3×" explicitly conditional, H2 **2–4× on
the GEMV term** at "high parity risk", H3 **1.5–3× prompt rate at 512**,
H4 **5–20× on the attention term**, and **H5's hard ceiling ≤1.15×** derived from
the measured **13 % idle** — which is the correct reason H5 ranks last. Risks are
stated with **bit-exactness first** (the engine is a parity engine); effort is
graded; limits are named (expert f32 slices may be L2-resident; the 2048 figure
is a model; `n_kv > 1024` untraced; the rising trend inside the high regime is
unexplained). **No measured improvement is claimed anywhere** — "No speedup is
claimed for any change; **no change was made**."

**Is "no perf claim" held?** Yes: no perf number exists (the instrument was
denied and that denial is the artifact), no gdb number, no "faster" claim (the
word appears only in the manifest's statement that it is *not* used), no cache
size named, no cross-hardware/quant/context transfer, and the one recommendation
carries a full pre-existing acceptance frame (0/48 token gate, S6 decode/prompt
baselines, GTT/`VmHWM` envelope, Qwen regression, plus "mechanism confirmed, not
guessed").

## 3. Findings / rework

| # | Severity | Finding | Required action | Owner |
|---|---|---|---|---|
| 1 | Minor | **Stale 40-CU occupancy divisors.** `artifacts/code-path.md:106-108` says "48 wavefronts over **40** CUs = **1.20** wavefronts/CU", "64 wavefronts (**1.60**/CU)", "router 8 wavefronts (**0.20**/CU)"; `:155` says "**0.03** wavefronts/CU measured"; `artifacts/hypotheses.md:149` "only **1.2** wavefronts/CU" and `:166` "**1.2–1.6** wavefronts/CU". The agent exposes **16** CUs (`agent_info.csv` `Cu_Count = 16`; `rocminfo` "Compute Unit: 16" — both re-verified by me), and the committed `rocprof-summary.txt` §B already carries the correct ratios (**3.00**, **4.00**, **0.50**, **0.06** wfx/CU). So these five [M]-tagged figures contradict the artifact they cite — and the handoff §11 log states occupancy was restated, but the restatement did not reach these lines. **Impact: none on the conclusion** — the corrected values *strengthen* it (48 wavefronts over 16 CUs = 3.0/CU, not 1.20; attention = 1 wavefront on 1 of 16 CUs = 0.06/CU, i.e. 15/16ths idle). No AC depends on them. | Correct the five lines to the 16-CU ratios in the next bundle pass (no re-measurement needed — the values are in the bundle). Not a rework trigger. | Architect / next coder pass |
| 2 | Minor | **Launch-family call count inconsistent with its own figure.** `artifacts/hypotheses.md:316-317` (H5): "ltrace inflates this to **10.76 s / 42.7 %** because it intercepts **~193 000** launch-family calls". I recomputed from `artifacts/ltrace-16.txt`: the 6-symbol family that yields **10.756638 s = 42.74 %** is **217 994** calls; 192 586 is the 5-symbol subset (9.576 s = 38.05 %); `hipLaunchKernel` alone is **2.486 s = 9.88 %**. The time/% and the count come from different symbol sets. The *substantive* claim (launch cost is **2.0 %** of wall per the low-overhead rocprofv3 timestamps; ceiling ≤1.15×) is unaffected. | Same class as QAQC finding 2; correct the count to ~218 000 (or restate as the 5-symbol set). Not a rework trigger. | Architect / next coder pass |
| 3 | Minor (QAQC #1, **confirmed**) | `hashes-notes.txt:69`: "the rows reproduce `artifacts/per-position-p1024.txt` **exactly**". The committed rows-only extract reproduces the per-`n_kv` table and the two-regime fit (knee 497, 26.17/66.87 µs, 2.56×) exactly, but **4 span/floor-derived lines differ by 0.1–0.2 %** (floor 0.678 vs 0.680 s/pos) because the extract holds attention rows only. The authoritative 499 MB trace is digest-pinned `d754ca62…` and **reproduces the artifact byte-identically** (re-verified by me). No AC depends on the rows-only derivation. | Read "exactly" as applying to the attention measurements; the floor/model lines require the pinned full trace. Wording fix only. | Architect |
| 4 | Minor (QAQC #2, **confirmed**) | `manifest.md:141-143` (§4 note 6) compresses the ltrace figure into "`hipLaunchKernel` at **42.7 %** of library time" — 42.7 % is the **launch-family** total (6 symbols, 10.757 s of 25.168 s); `hipLaunchKernel` alone is **9.88 %**. `hypotheses.md` H5 states it precisely, the arithmetic verifies exactly, and both artifacts are kept. | Wording fix in the manifest only; the claim of record uses the rocprofv3 timestamps. | Architect |
| 5 | Minor (mine) | **`scripts/assemble-test-output.sh` is not idempotent and writes into the bundle it certifies.** It writes `test-output.txt` in place and stamps the current UTC time and the current repo short SHA, so a reviewer who follows the handoff §13 re-run step **dirties the bundle** and breaks `hashes.txt` until the file is restored. *(I hit exactly this: my re-run rewrote the file; I restored it with `git checkout --` and re-verified `sha256sum -c hashes.txt` = 68/68 OK and `git status` clean — the bundle is byte-identical to HEAD.)* The delivered file is nevertheless faithful: I reconstructed it independently and it matches except the two run-specific header lines. | Make the assembler write to stdout (or a caller-chosen path) and/or fix the timestamp, so the documented re-run step is side-effect free. Not a blocker for this handoff. | Architect / next coder pass |
| 6 | Minor (mine) | **`artifacts/shape-attribution.txt` was produced by an ad-hoc grouper that is not committed** (`commands.log:92-93`: "python3 \<ad-hoc shape grouper, kept at /tmp/.../bw.py and re-committed as artifacts/shape-attribution.txt"). Its content is corroborated by the committed `analyze_trace.py` §B (same per-shape calls / avg_us / wfx) and the element-count rule is stated in the artifact's own header line, so the GB/s column is re-derivable — but the exact script is not in the bundle, unlike every other derived table. | Commit the grouper next time, or cite `analyze_trace.py` §B as the source of record for the shape rows. Not a blocker. | Architect / next coder pass |
| 7 | Observation (not a defect of HO-020) | **HO-021 interaction.** The live Strata tree has moved to `strata-021-attn-scores` @ `23b4ba47` ("HO-STRATA-021: attention score buffer overflow — `k_mha_decode` goes block-per-head with `n_kv`-sized dynamic shared memory") and `build-deepseek/strata` is now `32ca569e…` (mtime Dec 9). This **is** HO-021's fix of the `scores[256]` issue that HO-020 recorded as an uncharacterised observation (manifest §4 item 11, `code-path.md` §2, `hypotheses.md` §5). HO-020 **made no claim** about that array's behaviour or cost, so HO-021's fix **does not invalidate any HO-020 claim** — the mention is historical. **But:** the workflow repo contains **no `HO-STRATA-021` handoff, no `STATUS.md` row and no `workflow/evidence/HO-STRATA-021/` bundle**, while the Strata commit cites one ("Evidence: HO-STRATA-021 bundle") and `HO-020` §12 already lists HO-STRATA-021 as "not written". | The architect to confirm where HO-021's records live (or create them) **before HO-021's own audit** — the source change is already in the tree while its workflow record is absent. Out of HO-020's scope; **not** a blocker for this handoff. | Architect |
| 8 | Observation | `code-path.md` §6 says the decode line "agree[s] to within **2 %**"; the unrounded arithmetic is `0.65 + 0.02 + 0.493 = 1.163` vs S6's 1.134 → **≈2.6 %** (the prompt line is 0.841 vs 0.837 → 0.5 %, as stated). | Cosmetic rounding statement; no AC depends on it. | Architect |

**No rework is required.** No acceptance criterion failed, no artifact is missing,
no secret was found, no guard rail was crossed, and every headline number
re-derived byte-identically from the committed/pinned traces. Findings 1, 2, 5, 6
and 8 are **documentation-precise** corrections to narrative artifacts, not
defects in the measurement, the method or the diagnosis; findings 3 and 4 are the
QAQC minors, confirmed; finding 7 is a record-keeping observation for the
architect about a *later* handoff.

## 4. Verdict

**PASS.** HO-STRATA-020 is a methodologically sound diagnosis, and the evidence
supports the claims — I re-derived the numbers rather than reading them.

- The method is right: the instrument that the handoff asked for (`perf`) was
  **denied** on this host, the denial was **recorded verbatim**, the sysctl was
  **not** touched, and no IPC/cycles/cache-miss figure was invented to fill the
  gap. The §6-authorised substitute (`/proc` + `amd-smi` + `rocprofv3 --hip-trace`
  + `ltrace` + `strace`) is named, reproducible and cross-instrumented.
- The hotspot is **measured, not guessed**: GPU-bound (kernel time **87.0 %** of
  wall, **sum = union** ⇒ zero overlap) while the host core spins in
  `hipStreamSynchronize` (**84.9 %**) and all syscalls take **3.5 %**; the **LM
  head is 492.6 ms = 43.4 %** of every generated token, machine-checked by the
  **20 OK / 0 BAD** shape↔call-site mapping; attention is **serial** in a
  **16-thread / 1-wavefront** kernel with a measured **2.56× cost step at
  n_kv ≈ 497** (26.17 → 66.87 µs) that explains the superlinear prompt rate.
- The hypotheses are **honest**: gains are projections with named assumptions and
  floors (H5's ceiling **≤1.15×** from the measured 13 % idle), risks
  (bit-exactness first) and effort are stated, six candidates are **refuted with
  measured reasons**, and **nothing claims a measured improvement**.
- The **"no perf claim"** line holds throughout.
- **Pins**: all **11** commit pins re-verified byte-exactly; the handoff blob is
  unchanged between CODER_DONE and coder HEAD; `build-hip/strata` is still
  `d58ee239…`; the evidence gate is a **fixed point** at **88 checks / 0
  warnings**, byte-identical to the stored artifact; all **68** bundle hashes
  verify; `test-output.txt` is a byte-faithful concatenation.

**Conditions (non-blocking, to be carried into the architect's next pass):**

- **C-1** — QAQC minor *#1*: `hashes-notes.txt` "**exactly**" is to be read as
  applying to the attention measurements; the floor/model lines require the
  digest-pinned full 499 MB trace (which I re-ran: byte-identical). Wording fix;
  no AC depends on it.
- **C-2** — QAQC minor *#2*: the ltrace **42.7 %** is the **launch-family** total
  (6 symbols), `hipLaunchKernel` alone is **9.88 %**; the claim of record uses the
  rocprofv3 timestamps (**2.0 %** of wall). Wording fix in the manifest; same
  class as my finding 2.
- **C-3** — **HO-021 interaction**: HO-020's `scores[256]` mention is **historical**
  and no HO-020 claim depends on it; the architect must confirm HO-021's workflow
  records (handoff, STATUS row, evidence bundle) before HO-021's own audit, since
  its source change is already in the tree (finding 7).
- **C-4** (mine) — the five stale **40-CU** occupancy lines (finding 1) and the
  launch-family call count (finding 2) to be corrected to the values already
  present in the bundle; no re-measurement required.

**State transition: `AUDIT_REVIEW` → `ARCHITECT_APPROVAL`.**
This report and `workflow/evidence/HO-STRATA-020/` are the record.

**`AUDITOR_TO_ARCHITECT`** — the architect reviews the criteria, the evidence and
this audit, then signs `templates/ARCHITECT_APPROVAL.md`. The auditor does not
final-approve and does not merge.

## 5. Owner-task oversight

Not applicable — HO-STRATA-020 is an architect-issued handoff, not an owner task.
(No `OT-STRATA-020` exists; `workflow/handoffs/OT-STRATA-001.md` is the only owner
task on record and it is closed.)

## 6. Statement

I did not modify code, tests, docs, configuration, `STATUS.md`, `DECISIONS.md` or
the handoff. **This report is the only artifact I wrote.**

Full disclosure of one side effect I caused and reversed: running the handoff's
documented re-run step `bash workflow/evidence/HO-STRATA-020/scripts/assemble-test-output.sh`
**rewrote `workflow/evidence/HO-STRATA-020/test-output.txt` in place** (the
script stamps the current UTC time and repo short SHA). I restored the file with
`git checkout --` and re-verified afterwards that `sha256sum -c hashes.txt` =
**68/68 OK**, `git status --porcelain -uall` = **empty**, and the bundle is
byte-identical to HEAD `6ab9fbd`. The side effect is recorded as finding 5 so the
architect can make the documented re-run step side-effect free for the next
reviewer.

All re-derivation outputs were written to `/tmp/opencode/audit-020/`; nothing
else was written outside this report.
