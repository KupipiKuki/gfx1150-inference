# Evidence manifest — HO-STRATA-017

| Field | Value |
|---|---|
| **Handoff** | HO-STRATA-017 rev 2 — DeepSeek S6/S7: baseline, GTT/`dmesg` envelope, HO-007 regression |
| **Type / state** | CODER_TO_QAQC (measurement; no source change) |
| **Author / date (UTC)** | Primary Coder (`coder-primary`, `alibaba-token-plan/qwen3.8-flash`) / 2026-11-29→30 |
| **Branch (workflow)** | `wp/strata-017-s6-envelope`; base `main` @ `fcc1a7e`; rev-2 re-issue commits `5779569`/`33522ca` |
| **Strata** | **read-only** `strata-016-deepseek-s5` @ `3c2f89555ad5723e4ecfa8e1995fc8921d93b556`, `git status --porcelain` empty at every phase boundary; **no source, build, or tree change** (AC-10) |
| **Engine** | `/home/kupipi/Documents/git/strata/build-deepseek/strata` `8b84f55a8332…6432` (used as built); control `/home/kupipi/Documents/git/strata/build-hip/strata` `d58ee2398596…5858` (never rebuilt) |
| **Environment** | Linux 7.0.0-42-generic · gfx1150 (Radeon 890M iGPU, Ryzen AI 9 HX 370, 24 CPUs) · ROCm 10.1 `/opt/rocm/core-10.1` (`LD_LIBRARY_PATH`) · amd-smi 27.1.0+7da43026 · GNU time (distro build, "UNKNOWN" version banner) · Python 3.14.10 · RAM 91 GiB, Swap 0 |
| **Working directories** | engine/wrapper: `/home/kupipi/Documents/git/strata` (set inside `scripts/walltime_run.py`); bundle/gates: `/home/kupipi/Documents/git/gfx1150-inference` |

## Profiles (one per claim — §5)

| # | Profile | What was measured under it |
|---|---|---|
| **P-DS** | gfx1150 / Radeon 890M / Ryzen AI 9 HX 370 / ROCm 10.1 / **DeepSeek-MoE-16B-base Q4_K_M** (`f00ecd83…`) / **greedy** / P1 prompt `549,6077,280,7239,317` / 64 generated tokens / `--max-context 4096` (the build's clamp) / block-0 assertion ON (built in) | AC-2 determinism, AC-3 decode baseline, AC-4 prompt baseline (512/2048/4095 + 1), AC-5 GTT/RSS, AC-6 dmesg |
| **P-QW** | same host / **Qwen3.6-35B-A3B Q4_K_XL** pack (`Documents/models/gguf/qwen3.6-35b-a3b/`, 22 853 663 008 B) / HO-007 command `--tokens 760,6511,314,9338,369 --n 32 --max-context 1024` / 32 tokens | AC-7 regression on `build-deepseek` **and** `build-hip` |

No claim transfers between profiles, to other quants, other context lengths,
or other hardware. **These numbers are a first baseline on one host — not a
guarantee and not a target.** (Handoff §5.)

## Method (rev-2 §11 decisions, binding)

- **1a — external differential wall clock.** The DeepSeek path emits no tok/s
  line (Finding 1, §11). The committed wrapper `scripts/walltime_run.py` times
  the engine process (`time.perf_counter` around `/usr/bin/time -v -o
  <file>`), so `decode_tok/s = 63 / (wall(B) − wall(A))` for `--max-new 64` vs
  `--max-new 1` at the same prompt: model load, prompt prefill, process +
  allocator startup cancel in the difference. GNU-time `Elapsed` is the raw
  citation column; three A/B pairs, **median** reported.
- **2a — context.** The prompt baseline tops at **4095 + 1 = 4096**.
  **4096 + 1 was never run**: the ds path clamps `max_context` to 4096
  (`ds_engine.cu:707`) and has no fit guard; `n_total = 4097` would write OOB
  past the KV cache (carried engine Finding 2, §11 — recorded, not fixed here).
- **3 — argv.** Prompts are passed as one long `--tokens` string built from the
  committed token files (`prompts/prompt_<N>.tokens`, `scripts/gen_prompt.py`);
  the ds path has no `--tokens-file`.
- Prompt rate = slope `(N2−N1)/(wall(N2)−wall(N1))` over
  512→2048 and 2048→4095 (all `--max-new 1`), per-repeat triplets + medians.
- GTT: `amd-smi metric -g 0 -m` pre/post + background 0.2 s poll
  (`scripts/gtt_poll.sh`) around **one dedicated** `env64` run — never around a
  timed pair (§6, poll must not distort). RSS high-water = GNU-time
  `Maximum resident set size` of that run. `dmesg -T` before/after;
  new-lines diff; `amdgpu` error/reset grep.

## 1. Commands

All in `commands.log` (cwd, env, exit codes). Section map: environment →
AC-1 pins → generators → AC-2+AC-3 sequence → AC-4 → AC-5+AC-6 envelope →
AC-7. Raw captures live under `artifacts/`; the `/tmp/opencode/HO-STRATA-017/`
staging was copied in, never edited.

## 2. Results ↔ acceptance criteria

| # | Criterion | Observed (all values cite artifacts/) | Pass? |
|---|---|---|---|
| AC-1 | pins | `artifacts/ac1-pins.txt`: `3c2f89555`, clean; `8b84f55a…`; `d58ee239…`; pack `f00ecd83…`; `ds_engine.cu` `9f49e0b2…` (= HO-016 pin for `3c2f89555`) | **PASS** |
| AC-2 | 64 greedy tokens, deterministic | `artifacts/ac2-determinism.txt`: cmp B1≡B2, B1≡B3 exit 0; first 16 = `8913 13 185 40619 317 254 6077 280 7239 13 185 40619 317 254 6077 280` (S5 P1) | |
| AC-3 | decode baseline | `artifacts/ac3-decode.txt`: RAW three pair values + median = MED tok/s; TSV `artifacts/runs.tsv` rows A1–B3 | |
| AC-4 | prompt baseline | `artifacts/ac4-prompt.txt`: medians per length RAW; slopes 512→2048 RAW / MED; 2048→4095 RAW / MED; generator + token files committed | |
| AC-5 | GTT/RSS | `artifacts/amd-smi-gtt-envelope.txt`: TOTAL_GTT RAW; peak USED_GTT RAW MB; `artifacts/ac5-rss.txt`: VmHWM RAW; no OOM | |
| AC-6 | dmesg | `artifacts/dmesg-health.txt`: new lines RAW; amdgpu error grep = "none new" / lines | |
| AC-7 | Qwen regression | `artifacts/qwen-regression.txt`: diff exit 0 on **both** builds vs HO-007 file (`d66cf460…`) | |
| AC-8 | evidence gate | `artifacts/check_bundle.txt` | |
| AC-9 | no claim w/o artifact; one profile | every row above cites a file; profiles table | |
| AC-10 | no source change | Strata `git status --porcelain` empty at every checkpoint (in each phase log); `git diff --stat 3c2f89555` empty | |

## 3. Limits and findings

- **Baseline, not a guarantee**: one host, one pack, greedy, this build
  (the built-in block-0 input assertion runs a synchronous dequant+compare per
  position — it is part of what "costs what it costs" means on this signed
  build; cancelling it would change the arithmetic path).
- Differential timing subtracts two **processes**; per-run load-time jitter
  enters the denominator. Raw values are reported, median of 3, and the GNU
  `Elapsed` cross-check is printed next to each value.
- The `env64` envelope run is a separate run under polling; GTT peaks are
  sampled at ~0.2–0.5 s cadence (`scripts/gtt_poll.sh`), so the true peak may
  be slightly higher than the maximum sample; the sample TSV is committed.
- **Carried engine finding (from §11, not fixed here):** ds path clamps
  `max_context` to 4096, no fit guard, OOB at `n_prompt + max_new > 4096`.
  A separate bugfix handoff should add the guard.
- Not tested (out of scope, §2): other quants, other context lengths,
  batching/MTP/speculation, `--serve`, OLMoE, `qwen4exp`, other hardware.
- The numbers describe the profile P-DS/P-QW rows only; no transfer claim.
