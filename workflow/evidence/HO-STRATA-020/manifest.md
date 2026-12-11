# Evidence manifest — HO-STRATA-020

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-020 — DeepSeek performance diagnosis (find the 0.88 tok/s hotspot) · type `ARCHITECT_TO_CODER` · **diagnosis only, no source change** |
| **Commit / branch (workflow)** | `wp/strata-020-perf-diagnosis`, base `main` @ `f02fe95`; CODER_DONE commits `d691f5a` (harness+pins) → `dfe98f7` (profiles+code path) → `264caf3` (budget+hypotheses) → `b7bce8d` (1024 trace) → this bundle's gate commits |
| **Strata** | **read-only** `strata-019-ds-fit-guard` @ `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3`; `git status --porcelain` empty, `git diff --stat 20bd0c5b1` empty, no untracked files (`artifacts/ac1-pins.txt`, `artifacts/ac6-tree-clean.txt`) — **no source, build or tree change** |
| **Engine used** | `/home/kupipi/Documents/git/strata/build-deepseek/strata` **`3a763ad6bc8bbb7ebfc3eaa4e1968587796e33787eb8575f37058d707a8dbdd7`** (the HO-019 rebuild), used as built. Control `build-hip/strata` **`d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858`** — never touched, never rebuilt, re-hashed after all runs |
| **Author / date (UTC)** | Primary Coder (`coder-primary`, `alibaba-token-plan/qwen3.8-flash` per DEC-054) / 2026-12-04 |
| **Environment** | Linux Mint 22.3, kernel 7.0.0-42-generic, AMD Ryzen AI 9 HX 370 + Radeon 890M iGPU (gfx1150), 24 CPUs, 92 GiB RAM, swap 0 · ROCm 10.1 at `/opt/rocm/core-10.1` (`LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib`) · amd-smi 27.1.0+7da43026 · rocprofv3 1.4.1 (git 7da43026) · perf 7.0.14 (**unusable: `kernel.perf_event_paranoid = 4`**) · gdb 15.1 (**cannot sample periodically — see §4**) · ltrace, strace · gcc 13.3.0 · Python 3.14.10 |
| **Working directories** | engine + all profiling runs: `/home/kupipi/Documents/git/strata`; bundle, gates, scripts: `/home/kupipi/Documents/git/gfx1150-inference`; live captures staged in `/tmp/opencode/HO-STRATA-020/` and **copied** (never edited) into `artifacts/` |

## Profile (one profile per claim — §5 of the contract)

**P-DS-HO20** — gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 / ROCm 10.1 /
DeepSeek-MoE-16B-base Q4_K_M pack `f00ecd83d2fc…` / **greedy** /
`--max-context 4096` / prompt P1 `549,6077,280,7239,317` (the S6 prompt) plus two
synthetic cycling prompts for the scaling runs / engine `3a763ad6…` /
**agent exposes `Cu_Count = 16`, `Wave_Front_Size = 32`, `Lds_Size_In_Kb = 64`**
(`artifacts/rocp-gpu16/trace_agent_info.csv`; `rocminfo` agrees).

Every number in `test-output.txt` and in the reports was produced under this
profile. Nothing here describes another GPU, another quant, another model family,
or a serving workload. The ~20× DeepSeek-vs-Qwen ratio is quoted from the signed
S6 baseline, **not** re-measured in this bundle.

## The finding (what QAQC is being asked to confirm)

| question | answer | where |
|---|---|---|
| CPU-bound or GPU-bound? | **GPU-bound on the kernel path.** The single host core is saturated (1.000 user + 0.015 system cores, 98.5 % user, main thread on-CPU 98.8 % of wall, all syscalls 3.5 % of wall) but it is **spinning inside `hipStreamSynchronize`** (20.272 s = 84.9 % of wall), while GPU kernel time is **87.0 % of the wall with zero overlap**. `hipLaunchKernel` is 0.472 s = 2.0 %. | `cpu64-summary.txt`, `rocprof-summary.txt` §A/§C, `strace-16.txt` |
| which kernels | **`k_f32_matvec` 12.567 s = 52.6 % of wall** and **dequantise-to-f32 7.900 s = 33.1 %** (16-token run); at prompt 1024 the picture flips: **`k_mha_decode` 842.53 s = 54.6 %** | `rocprof-summary.txt`, `call-site-budget.txt`, `kernel-stats-p1024.txt` |
| why they are slow | under-parallelised and traffic-inflated: expert GEMVs launch 48–64 wavefronts over 16 CUs (3.0–4.0/CU) and achieve **2.0–2.4 GB/s** useful; `k_mha_decode` launches **16 threads = 1 wavefront on 1 of 16 CUs**; `matvec()` re-dequantises its whole operand into one 781 MiB scratch **per call** | `shape-attribution.txt`, `call-site-budget.txt`, `ds_engine.cu:151,161` |
| biggest single item | the **LM head, 492.6 ms of every generated token** (146.8 ms Q6_K dequant of 209 715 200 elements + 345.8 ms f32 GEMV over 102 400 rows) = **43.4 %** of the 1.135 s/token; invisible in the prompt rate because `compute_logits` is gated on generation (`ds_engine.cu:985`) | `call-site-budget.txt`, `code-path.md` §1/§6 |
| prompt superlinearity | attention costs **26.17 µs per KV element** up to n_kv 496 and **66.87 µs** above — a measured **2.56× step at n_kv ≈ 497** (K footprint 4.07 MB/layer/tensor). Fitted only ≤1025, floor+curve predicts S6's 512/2048 rates at +5.9 % / −7.6 %; a linear-only model misses 2048 by −48 % | `per-position-p1024.txt`, `per-position-p128.txt` |
| experts resident (not SSD)? | **yes** — `USED_GTT` 14 966 MB mean / 15 174 MB max and flat across the 64-token run, `Swaps: 0`, engine reports 14.703 GiB device bytes after load, 11 `pread64` total | `amd-smi-samples.txt`, `cpu64-summary.txt`, `strace-16.txt` |
| are the signed S6 numbers reproduced? | untraced 64-token run wall **78.331 s** vs S6's 77.022–77.986 s, and its `gen:` line starts with the signed P1 16-token sequence | `runs/cpu64.meta.txt`, `parity-of-profiled-runs.txt` |

## 1. Commands

All are in `commands.log` with cwd, env and exit code. Raw captures are under
`artifacts/`; `test-output.txt` is a **concatenation of those files only**
(`scripts/assemble-test-output.sh`) so no number can enter through transcription.

| # | Command (abbreviated — full text in `commands.log`) | CWD | Exit | Output |
|---|---|---|---|---|
| 1 | `git rev-parse HEAD; git status --porcelain; sha256sum build-deepseek/strata build-hip/strata; sha256sum <pack>` | strata | 0 | `artifacts/ac1-pins.txt` |
| 2 | `uname -a; lscpu; free -b; amd-smi version; perf --version; rocprofv3 --version; cat /proc/sys/kernel/perf_event_paranoid` | gfx1150 | 0 | `artifacts/env.txt` |
| 3 | `perf stat -e task-clock,cycles,instructions true` | strata | **255** | `artifacts/perf-denied.txt` (**denied — recorded verbatim**) |
| 4 | `perf record -o …/smoke.data -- sleep 0.3` | strata | **255** | same file (**denied — recorded verbatim**) |
| 5 | `bash scripts/gdb_attempt.sh <out>` (4 mechanisms) | tmp | 143 on last | `artifacts/gdb-attempt.txt` (**failed — recorded**) |
| 6 | `FINE=1 … scripts/profiled_run.sh cpu64 5 64 <out> 0.2` | strata | 0 | `amd-smi-samples.txt`, `runs/cpu64.*` |
| 7 | `python3 scripts/cpu_summary.py <proc.tsv> <cpu.tsv> 78.331 69` | gfx1150 | 0 | `artifacts/cpu64-summary.txt` |
| 8 | `SAMPLER=0 PREFIX="rocprofv3 … --hip-trace --stats --" scripts/profiled_run.sh gpu16 5 16 <out>` | strata | 0 | `rocp-gpu16/`, `runs/gpu16.*` (wall 23.882 s) |
| 9 | `python3 scripts/analyze_trace.py <kt.csv> <api.csv> 23.882` | gfx1150 | 0 | `artifacts/rocprof-summary.txt` |
| 10 | shape grouping over `trace_kernel_trace.csv` | gfx1150 | 0 | `artifacts/shape-attribution.txt` |
| 11 | `python3 scripts/call_site_budget.py <kt.csv> 5 16 23.882` | gfx1150 | 0 | `artifacts/call-site-budget.txt` (**20 OK / 0 BAD**) |
| 12 | `ltrace -c -l libamdhip64.so.7 -o … strata --max-new 16 …` | strata | 0 | `artifacts/ltrace-16.txt` (wall 27.952 s) |
| 13 | `strace -c -o … strata --max-new 16 …` | strata | 0 | `artifacts/strace-16.txt` (wall 23.429 s) |
| 14 | `PREFIX="rocprofv3 … --" scripts/profiled_run.sh p128 128 1 <out>` | strata | 0 | `rocp-gpu128/` (wall 90.082 s) |
| 15 | `PREFIX="rocprofv3 … --" scripts/profiled_run.sh p1024 1024 1 <out>` | strata | 0 | `rocp-gpu1024/` (wall 1543.089 s) |
| 16 | `python3 scripts/per_position.py <trace> 28 2048` ×2 | gfx1150 | 0 | `per-position-p128.txt`, `per-position-p1024.txt` |
| 17 | `python3 scripts/gguf_meta.py <pack>` | strata | 0 | `artifacts/gguf-metadata.txt` |
| 18 | `git diff --stat 20bd0c5b1; git status --porcelain -uall; sha256sum build-hip/strata` | strata | 0 | `artifacts/ac6-tree-clean.txt` |
| 19 | `bash scripts/assemble-test-output.sh` | gfx1150 | 0 | `test-output.txt` |
| 20 | `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-020 --strict` | gfx1150 | 0 | `artifacts/check_bundle.txt` |

## 2. Acceptance criteria ↔ evidence

| # | Criterion | Command | Observed | Pass? |
|---|---|---|---|---|
| **AC-1** | pins; read-only tree | #1 | `20bd0c5b1bfeff…` clean; `3a763ad6…`, `d58ee239…`, pack `f00ecd83…` (= handoff §3) | **PASS** |
| **AC-2** | CPU profile: utilisation/IPC + top symbols, CPU- or GPU-bound stated | #3–#7, #12, #13 | `perf` **denied verbatim**; delivered instead: 1.000 user + 0.015 system cores (98.5 % user), on-CPU 98.8 %, syscalls 3.5 % of wall; top host symbols by time from the HIP trace (`hipStreamSynchronize` 20.272 s = 84.9 % of wall, `hipLaunchKernel` 0.472 s = 2.0 %) and independently from ltrace (`hipStreamSynchronize` 47.97 % of library time). Verdict: **GPU-bound**, host core saturated spinning on the GPU. **No IPC / no cache-miss counters exist on this host** (paranoid=4) — recorded, not invented. | **PASS with a documented substitute** (handoff §6 authorises exactly this fallback) |
| **AC-3** | GPU profile: top kernels, launch counts, GPU idle fraction, GTT/power | #8–#11, #14–#16, #6 | 46 725 dispatches, 14 distinct names, kernel sum 20.770 s, busy-union 20.770 s (**no overlap**), **busy 87.0 % / idle 13.0 %** of wall; top kernels with counts and per-shape occupancy; amd-smi at ~0.55 s achieved cadence: GTT mean 14 966 / max 15 174 MB, power 41.1 W, gfxclk 2853 MHz, DRAM 41.9 GB/s combined | **PASS** |
| **AC-4** | code-path classification, cited file:line | `artifacts/code-path.md` | experts on **GPU**, **one at a time** (`ds_engine.cu:502-518`), **no grouped GEMM**; dequant-to-f32 **per call** (`:151,161`); attention serial per token in a **16-thread** kernel (`:392`, `ds_kernels.cu:31-66`); **no expert cache** (only hit is the comment saying it is absent); **no batching** — prefill is a per-position loop (`:948-983`); `native_mmvq.hpp` included at `:11` and **never called** | **PASS** |
| **AC-5** | ≥3 ranked hypotheses with for/against, gain, risk, effort + one recommendation | `artifacts/hypotheses.md` | 5 ranked hypotheses + **6 refuted** candidates (SSD, bandwidth, launch overhead, host math, throttling, the 4096 clamp), each with measured evidence for and against, bounded projections labelled *projected*, risk and effort; **one recommendation** in two steps with the acceptance frame | **PASS** |
| **AC-6** | no source change; build-hip intact | #18 | `git diff --stat 20bd0c5b1` empty; `git status --porcelain -uall` empty; `build-hip/strata` = `d58ee239…`; `build-deepseek/strata` = `3a763ad6…` (mtime still Nov 30 22:32 — never rebuilt) | **PASS** |
| **AC-7** | `check_bundle --strict` PASS, fixed point | #20 | see `artifacts/check_bundle.txt`; convergence demonstrated in `commands.log` | **see §6 below** |
| **AC-8** | no claim beyond the evidence | grep | every number in `code-path.md` / `hypotheses.md` carries a `[S]`/`[M]`/`[I]` tag with its artifact or file:line; all gains are marked **⟶projected**; the word "faster" is not used as a claim about an unmeasured build | **PASS** |

## 3. Artifacts and hashes

`hashes.txt` carries the SHA-256 of every file in this bundle except
`hashes.txt` itself, as repo-relative paths (machine-generated:
`find … -type f | LC_ALL=C sort | sha256sum`).

Machine-external and non-repo-relative items are recorded in
`hashes-notes.txt`, not in `hashes.txt`:

| Artifact | Where | SHA256 |
|---|---|---|
| DeepSeek-Q4_K_M pack | `…/deepseek-moe-16b-base-q4_k_m.gguf` (blob `f00ecd83…`) | `f00ecd83d2fc4f28d1d5531c9583ed9c07452263c84590167bbe014f65c330f5` = handoff §3 |
| engine used | `strata/build-deepseek/strata` | `3a763ad6bc8bbb7ebfc3eaa4e1968587796e33787eb8575f37058d707a8dbdd7` |
| control (untouched) | `strata/build-hip/strata` | `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` |
| Strata tree | `strata` @ `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3` | pinned by commit; the two files this report cites are pinned by blob in `hashes-notes.txt` |
| full p1024 kernel trace | `/tmp/opencode/HO-STRATA-020/gpu1024/rocp/p1024_kernel_trace.csv` (499 MB, not committed) | digest in `hashes-notes.txt`; the `k_mha_decode` rows and the stats CSV **are** committed |
| full gpu16 / gpu128 traces | committed gzipped: `artifacts/rocp-gpu16/kernel_trace.csv.gz`, `hip_api_trace.csv.gz`, `artifacts/rocp-gpu128/kernel_trace.csv.gz` | in `hashes.txt` |
| prompts P1 / 128 / 1024 ids | `artifacts/runs/prompt{128,1024}.tokens.txt`; P1 is the literal `--tokens` argv in every `runs/*.meta.txt` | in `hashes.txt` |

## 4. Failures, skips, limits (raw, not paraphrased)

**Failures of instruments (all recorded, none worked around silently):**

1. **`perf stat` / `perf record` denied.** `Error: No supported events found.
   Access to performance monitoring and observability operations is limited.` …
   `perf_event_paranoid setting is 4`; `perf record` also reports
   `Missing support for build id in kernel mmap events` and
   `Failure to open any events for recording`. exit 255 each
   (`artifacts/perf-denied.txt`). No passwordless sudo (`sudo -n true` →
   `sudo: a password is required`, exit 1). **`/proc/sys/kernel/perf_event_paranoid`
   was NOT changed** — that is a host-state change outside the guard rails, and it
   would alter the profile being measured. **Consequence: AC-2's cycles/IPC/cache-
   miss counters do not exist in this bundle.** Not substituted with estimates.
2. **gdb periodic sampling failed**, four documented mechanisms
   (`artifacts/gdb-attempt.txt`): `gdb.events.stop.wait` → `AttributeError`;
   `gdb.check_events` → `AttributeError`; polling `newest_frame()` after
   `interrupt` → `error('Selected thread is running.')`, on a spin target **and**
   on the engine itself. Not a symbol problem: the binary is `not stripped`,
   `.symtab` present, 15 794 symbols. The final `gdb --batch` did not tear down
   within the harness timeout (exit 143) and its leftover processes were killed.
3. **`amd-smi metric -g 0 -m <METRIC>` (selective form) is broken** on this build:
   `AmdSmiInvalidParameterException: Parameter '…' is invalid`. Worked around by
   reading the full table once per sample and parsing it with awk (documented in
   `scripts/proc_sampler.sh`).
4. **First `rocprofv3` launch failed**: `error: unrecognized arguments: …` because
   rocprofv3 requires `--` before the application. Kept in `commands.log`, not
   hidden. A second bad form (`-f "sw_ctk_kernel_%i.csv"`) was rejected as an
   invalid `--output-format` choice.

**Caveats on the delivered measurements:**

5. **Cadence**: the handoff asks for 0.2 s `amd-smi` sampling. Each `amd-smi
   metric` call costs ~0.15–0.30 s here, so the **achieved** interval is
   ~0.55–0.60 s (the `dt` column of `amd-smi-samples.txt` is the real value, not
   the requested one). The `/proc`-only sampler reaches ~0.067 s (1 145 samples).
   GTT and power trends are unaffected; per-token microstructure is not resolved
   by the amd-smi series.
6. **Traced runs are slower than untraced ones.** `rocprofv3` and `ltrace` add
   per-call cost: the ltrace run reports the **launch family** at 42.7 % of library (`hipLaunchKernel` alone 9.88 %; rocprofv3 2.0 %)
   time purely from tracer overhead, whereas the timestamp-based rocprofv3 HIP
   trace puts all launch-family calls at 2.0 % of wall. **Where the two disagree,
   the rocprofv3 timestamps are used**; both artifacts are kept and the
   discrepancy is explained in `hypotheses.md` §2/H5.
7. **Nothing in this bundle is a tok/s claim about a fix.** The rates quoted
   (0.88 / 0.30 tok/s, 1.134 s/position) are S6's signed numbers, cited from
   `HO-STRATA-017-APPROVAL.md` §3; my own walls are used only to attribute time.

**Not tested (and why):**

8. `n_kv > 1024` was not traced: a 2048-position traced run costs ~1.5 h and its
   trace would be ~1 GB. The 2048 behaviour is inferred from S6's wall clocks and
   the two-regime fit, and is labelled as such.
9. No change was made to `perf_event_paranoid`, no `LD_PRELOAD` interposer, no
   symbol build, no rebuild, no counter collection (`rocprofv3 --counter` was not
   attempted because `perf_event_open` is the same denied path). The handoff's
   "if a symbol build is needed, raise a deviation first" was respected by not
   needing one.
10. The OOB guard, the 4096 clamp, serving/API, long context beyond 1024 traced,
    other model families and other quantisations are out of scope (§2 of the
    handoff).
11. **One adjacent observation, recorded and NOT characterised**: `ds_kernels.cu:37`
    declares `float scores[256]` and indexes it to `n_kv` (`:45,51,55`), which
    `ds_engine.cu:978` lets reach `max_context` = 4096; the trace shows
    `Scratch_Size = 1040 B` per thread for that kernel. This bundle makes **no
    claim** about its behaviour or its cost. It is flagged for the architect to
    triage separately, because it is a correctness question, not a performance one.

## 5. Environment notes

- `LD_LIBRARY_PATH=/opt/rocm/core-10.1/lib` for every engine invocation (the only
  env change; no `HSA_*` or `GFX_*` overrides were set, and none were needed).
- `kernel.perf_event_paranoid = 4`, `kernel.kptr_restrict = 1`,
  `kernel.yama.ptrace_scope = 1` (so ptrace works on **own descendants** only —
  which is why ltrace/strace/gdb-launch succeeded where gdb-attach could not).
- The engine emits `device-memory ring-buffer requested but profiling requires
  system-memory InterceptQueue; falling back to system-memory ring` under
  rocprofv3 — a rocprofiler queue-intercept notice, present in
  `runs/gpu16.transcript.txt`. It does not disable kernel tracing (46 725
  dispatches were captured) but it means **priority/CU-mask are not preserved
  during traced runs**.
- `swap = 0`; the pack is mmap'd at load (901 `mmap` / 795 `munmap`, all at load).
- No secrets, tokens or PATs appear in any file here; paths are local-user paths
  only.

## 6. Statement

- [x] Commands are reproducible (each is in `commands.log` with cwd, env, exit).
- [x] Outputs are raw; failures kept verbatim; `test-output.txt` is concatenation only.
- [x] No secrets.
- [x] Every claim cites an artifact or a `file:line`, tagged [S]/[M]/[I].
- [x] One profile per claim (P-DS-HO20); no cross-family or cross-hardware transfer.
- [x] No source change: `git status --porcelain` and `git diff --stat 20bd0c5b1` empty; `build-hip` = `d58ee239…`.
- [x] `check_bundle --strict` run to a fixed point (`artifacts/check_bundle.txt`).
