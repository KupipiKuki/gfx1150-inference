# HO-STRATA-020 — DeepSeek performance diagnosis (find the 0.88 tok/s hotspot)

| Field | Value |
|---|---|
| **ID** | HO-STRATA-020 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **DONE** (2026-12-11, **SIGNED**) — diagnosis of record; GPU-bound 87.0%, LM head 43.4%/token, attention knee 497; no source change. Approval `workflow/handoffs/HO-STRATA-020-APPROVAL.md`; see §11, §13, §14 |
| **Created / updated (UTC)** | 2026-12-04 / 2026-12-04 |
| **From → To** | Architect → Primary Coder (`coder-primary`) |
| **Work package** | `strata-020-perf-diagnosis` |
| **Branch (workflow)** | `wp/strata-020-perf-diagnosis` / base `main` @ `f02fe95` |
| **Branch (Strata)** | **read-only** at `strata-019-ds-fit-guard` @ `20bd0c5b1` — no new branch, no source change |
| **Priority / timebox** | P1 · 2 working days |
| **Predecessors** | HO-STRATA-017 (S6 baseline: 0.88 tok/s decode, 0.30 tok/s prompt), HO-STRATA-019 (fit guard) |
| **Decisions** | DEC-047, DEC-048, DEC-052, DEC-053, DEC-054 |

## 0. Why this is a diagnosis, not an optimization

S6 measured **0.88 tok/s** decode and **0.30 tok/s** prompt (superlinear:
0.84 → 2.74 s/position). That is ~20× below Qwen3.6 on the same host. Nobody
knows yet **where the time goes**. A handoff that changes kernels before the
hotspot is measured would be guessing.

This handoff produces a **profile with evidence** and a **ranked fix proposal**.
It does not change the engine.

## 1. Scope (in)

### 1.1 CPU profile

- `perf stat` on one 64-token run: task-clock, CPU utilization, cycles, IPC,
  cache misses.
- `perf record -g` (or `--call-graph dwarf`) on one 16-token run; `perf report
  --stdio --percent-limit 1` → top symbols/functions with % time. Keep the raw
  report in the bundle.
- State whether the run is **CPU-bound** (one or more cores saturated, GPU idle)
  or **GPU-bound**, with the numbers.

### 1.2 GPU profile

- `rocprofv3` kernel trace (or `--stats`) on one **16-token** run (the 64-token
  run is ~78 s; 16 is enough): top kernels by total time, launch counts, and the
  **GPU idle fraction** (sum of kernel time vs wall).
- `amd-smi metric` sampling during a 64-token run: GPU busy %, power, GTT
  (0.2 s cadence).
- The S6 GTT peak was **order 15 GB**; confirm whether the experts are resident
  (not SSD-bound) and say so with the sample.

### 1.3 Code-path classification (read-only, cite lines)

From `src/deepseek/**`, answer with file:line evidence:

- Where are the **routed experts** computed — GPU kernel, CPU loop, or a
  fallback? Is there a grouped GEMM, or one expert at a time?
- Is the **dense/attention** path a fused kernel or a per-layer loop? Is the
  **KV/attention** serial per token?
- Is there a **dequant-per-token** or f32 fallback on the hot path?
- Does the path use the **expert cache** at all, and does it batch tokens
  (prefill) or process one position at a time?

### 1.4 The deliverable: ranked hypotheses + a fix proposal

At least three hypotheses, each with evidence **for and against** from 1.1–1.3,
an **expected gain** (bounded, e.g. "removes the CPU expert loop: 5–10×"), the
**risk**, and the **effort**. Recommend one fix and say what it would be
measured against (the S6 baseline, same prompts, 0/48 token gate).

## 2. Out of scope

- Implementing any fix; changing `src/**`; rebuilding `build-hip/`.
- Promising a number; a performance claim on other hardware, quants or context.
- The OOB guard (done), the 4096 clamp (not lifted here), serving/API,
  long-context, other families.

## 3. Inputs

| Input | Path / hash |
|---|---|
| Strata tree | `/home/kupipi/Documents/git/strata` @ `20bd0c5b1` (`strata-019-ds-fit-guard`), clean |
| Engine build | `build-deepseek/strata` `3a763ad6…` (S19 rebuild); `build-hip/strata` `d58ee239…` |
| DeepSeek pack | Q4_K_M `f00ecd83…` |
| S6 baseline | `workflow/handoffs/HO-STRATA-017-APPROVAL.md` §3; `workflow/evidence/HO-STRATA-017/` |
| Tools | `perf`, `rocprofv3`, `amd-smi` (verified 2026-12-04) |

## 4. Acceptance criteria

| # | Criterion | Command / check | Expected |
|---|---|---|---|
| **AC-1** | Pins; read-only tree | `sha256sum build-deepseek/strata build-hip/strata`; `git rev-parse HEAD`; `git status --porcelain` | `3a763ad6…`, `d58ee239…`, `20bd0c5b1`, clean |
| **AC-2** | CPU profile | `perf stat` + `perf record -g` on one 64/16-token run; `perf report --stdio` | utilization/IPC + top symbols with %; CPU- or GPU-bound stated |
| **AC-3** | GPU profile | `rocprofv3` kernel trace on one 16-token run; `amd-smi` sampling on one 64-token run | top kernels by time, launch counts, GPU idle fraction, GTT/power |
| **AC-4** | Code-path classification | read `src/deepseek/**`; cite file:line | experts GPU/CPU, grouped GEMM or not, dequant/f32 fallback, attention/KV, cache, batching |
| **AC-5** | Ranked hypotheses + fix | the report | ≥3, each with for/against evidence, expected gain, risk, effort; one recommendation |
| **AC-6** | No source change | `git diff --stat 20bd0c5b1`; `build-hip` hash | empty; `d58ee239…` |
| **AC-7** | Evidence gate | `check_bundle --strict` | PASS, fixed point |
| **AC-8** | No claim beyond the evidence | grep | every number cites a command + file; no "faster" claim |

## 5. Evidence required

`workflow/evidence/HO-STRATA-020/`: `manifest.md`, `commands.log`,
`test-output.txt`, `artifacts/` (`perf-stat.txt`, `perf-report.txt`,
`rocprof-summary.txt`, `amd-smi-samples.txt`, the code-path notes with line
citations, `hypotheses.md`), `hashes.txt`, `hashes-notes.txt`.

The profile is the deliverable: raw, with the command and cwd for each.

## 6. Guard rails

- **No source change**; the Strata tree is read-only. If the profile needs a
  symbol build, say so and raise a deviation before rebuilding.
- Do not rebuild `build-hip/`; `build-deepseek` may be used as built.
- `perf`/`rocprofv3` may need permissions; if denied, record the exact error
  and use `amd-smi` + `/proc` sampling — do not invent numbers.
- No performance claim beyond the measured profile; no fix implemented.
- No secrets.

## 7. Dependencies / blockers

| Dependency | Owner | Status |
|---|---|---|
| S6 baseline | Architect | signed (`HO-017`) |
| Guard | Architect | signed (`HO-019`) |
| Profilers | environment | `perf`, `rocprofv3`, `amd-smi` present |

## 8. Definition of Ready — MET

- [x] ID/type/from/to/title; branches and base named
- [x] Scope/out-of-scope explicit
- [x] Inputs linked
- [x] Every criterion has a command/check
- [x] Evidence requirements runnable
- [x] Guard rails explicit (read-only)
- [x] Dependencies resolved
- [x] Priority/timebox set
- [x] No open `NEEDS_INFO`

## 9. Definition of Done

- [x] AC-1…AC-8 run; raw output in `test-output.txt` (AC-2 delivered through the
      §6-authorised fallback because `perf` is denied — see §11 and the manifest).
- [x] CPU + GPU profiles captured; **the hotspot is named with evidence**: GPU-bound.
      Kernel time = 87.0 % of wall with zero overlap; `k_f32_matvec` 52.6 % and
      dequant-to-f32 33.1 % of a 16-token run, while the host core is saturated
      **spinning in `hipStreamSynchronize`** (84.9 % of wall; syscalls 3.5 %).
      Largest single item: the LM head, 492.6 ms of every generated token (43.4 %).
- [x] Code-path classification with line citations (`artifacts/code-path.md`;
      20 machine-checked dispatch-count ↔ call-site predictions, 0 mismatches).
- [x] 5 ranked hypotheses + 6 refuted candidates; one recommended fix with
      expected gain (labelled *projected*), risk and effort
      (`artifacts/hypotheses.md`).
- [x] `check_bundle --strict` PASS, fixed point (`artifacts/check_bundle.txt`).
- [x] `CODER_DONE`; the QAQC record attached (§13).

## 10. Signatures

| Role | Name/agent | Date | Decision |
|---|---|---|---|
| Sender (Architect) | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-12-04 | **READY** |
| Receiver (Coder) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | 2026-12-04 | **ACCEPTED → CODER_DONE** |

## 11. Log

- 2026-12-04 Architect: created `READY`. The baseline is measured; the hotspot
  is not. Diagnose first.
- 2026-12-04 Coder: **accepted**, DoR checked in full (all §3 fields present, the
  Strata tree verified read-only at `20bd0c5b1` and clean, both binary digests
  matching §3, every AC runnable). State → `IN_PROGRESS`. No source edit made at
  any point.
- 2026-12-04 Coder: `perf stat` and `perf record` **denied** on this host
  (`kernel.perf_event_paranoid = 4`, exit 255, verbatim in
  `artifacts/perf-denied.txt`); no passwordless sudo; **the sysctl was not
  changed** (host-state change outside the guard rails, and it would alter the
  profile). Fell back to the §6-authorised route: `/proc` tick accounting,
  `amd-smi metric`, `rocprofv3 --hip-trace`, `ltrace`, `strace`.
  `cycles`/`IPC`/cache-miss counters therefore **do not exist** in this bundle and
  were not replaced with estimates.
- 2026-12-04 Coder: gdb-based periodic sampling attempted with four mechanisms
  and **failed** (`artifacts/gdb-attempt.txt`); the binary is not stripped, so
  symbols were not the obstacle. Recorded rather than worked around.
- 2026-12-04 Coder: **hotspot measured, not guessed** — GPU-bound; 87.0 % of wall
  in kernel time with zero overlap; the host core is spinning in
  `hipStreamSynchronize` (84.9 % of wall) while all syscalls take 3.5 %.
- 2026-12-04 Coder: profiled runs reproduce S6 (untraced 64-token wall 78.331 s vs
  S6's 77.022–77.986 s; `gen:` starts with the signed P1 16-token sequence).
- 2026-12-04 Coder: 1024-token traced run locates the **attention cost cliff at
  n_kv ≈ 497** (26.17 → 66.87 µs per KV element, a 2.56× step); the floor+curve
  model, fitted only on data ≤ 1025, predicts S6's 512/2048 prompt rates to
  +5.9 % / −7.6 %, where a linear-only model misses 2048 by −48 %. This is the
  measured explanation of the superlinear 0.30 tok/s.
- 2026-12-04 Coder: correction applied mid-run — this agent exposes
  **`Cu_Count = 16`** (`agent_info.csv`, `rocminfo` agree), not the 40 used in
  earlier notes, so occupancy figures were restated. The L2 size is not reported
  by any instrument here, so the bundle names the measured knee and footprint and
  **does not claim a cache size**.
- 2026-12-04 Coder: **one adjacent correctness observation, recorded and not
  characterised** (§4 item 11 of the manifest): `ds_kernels.cu:37` declares
  `float scores[256]` and indexes it to `n_kv`, which `ds_engine.cu:978` allows to
  reach 4096; the trace shows `Scratch_Size = 1040 B` per thread for that kernel.
  It is **outside this handoff's scope** — no claim is made about its behaviour or
  cost — but the architect should triage it, since HO-017/019 already track one
  out-of-bounds issue on this path and this is a second, independent candidate.
- 2026-12-04 Coder: **no deviation raised** — nothing in §1 required work outside
  the guard rails. State → `CODER_DONE`; QAQC record attached below.

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **Perf diagnosis** | **this file** | hotspot + ranked fixes, no source change | **READY** |
| Perf fix | HO-STRATA-021 (on the diagnosis) | a measured improvement, 0/48 unchanged | not written |
| OLMoE | HO-STRATA-018 (held) | tokenizer + family path (DEC-032) | held |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder (`coder-primary`, `alibaba-token-plan/qwen3.8-flash`) → QAQC |
| Date (UTC) | 2026-12-04 |
| Branch (workflow) | `wp/strata-020-perf-diagnosis` (base `main` @ `f02fe95`); bundle commits `d691f5a` → `dfe98f7` → `264caf3` → `b7bce8d` → the CODER_DONE + gate commits listed in `workflow/evidence/HO-STRATA-020/commands.log` |
| Strata | **read-only** `strata-019-ds-fit-guard` @ `20bd0c5b1bfeff7dee41c1e7d9a6a8d6dca7d4f3`; no new branch, no commit, no source/build/tree change (AC-6) |
| Engine | `build-deepseek/strata` `3a763ad6…` used as built; `build-hip/strata` `d58ee239…` untouched |
| Evidence | `workflow/evidence/HO-STRATA-020/` — `manifest.md`, `commands.log`, `test-output.txt`, `artifacts/` (profiles, raw traces, `code-path.md`, `hypotheses.md`), `hashes.txt`, `hashes-notes.txt`, `scripts/` |
| Deliverable | A **profile with evidence** + **5 ranked hypotheses + 6 refuted candidates** + one recommended fix with its acceptance frame. No fix implemented, per §0/§2. |
| **Claims QAQC must check** | (1) GPU-bound, not CPU-bound — from `cpu64-summary.txt` (1.000 user + 0.015 system cores), `rocprof-summary.txt` §A/§C (busy 87.0 %, idle 13.0 %, `hipStreamSynchronize` 84.9 % of wall, `hipLaunchKernel` 2.0 %), `strace-16.txt` (all syscalls 3.5 % of wall). (2) LM head = 492.6 ms per generated token = 43.4 % — `call-site-budget.txt` (20 OK / 0 BAD). (3) attention knee at n_kv ≈ 497 — `per-position-p1024.txt`. |
| **What QAQC must re-run** | `bash workflow/evidence/HO-STRATA-020/scripts/assemble-test-output.sh` then `python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-020 --strict` (must be exit 0 and match `artifacts/check_bundle.txt`). Re-derive the numbers from the committed traces without re-running the engine: `python3 workflow/evidence/HO-STRATA-020/scripts/analyze_trace.py <(gunzip -c artifacts/rocp-gpu16/kernel_trace.csv.gz)> <(gunzip -c artifacts/rocp-gpu16/hip_api_trace.csv.gz)> 23.882`; `… scripts/call_site_budget.py … 5 16 23.882` (expect `20 OK / 0 BAD`); `… scripts/per_position.py <p1024 trace> 28 2048`. Then the read-only pins: `cd /home/kupipi/Documents/git/strata && git rev-parse HEAD && git status --porcelain && git diff --stat 20bd0c5b1 && sha256sum build-deepseek/strata build-hip/strata`. |
| **Live re-measurement (optional, not required to PASS)** | `FINE=1 … scripts/profiled_run.sh cpu64r 5 64 /tmp/opencode/HO-STRATA-020-rerun 0.2` (~80 s, expected wall ≈ 77–79 s, `gen:` first 16 = signed P1) and a ~24 s `gpu16r` trace. These are **not** part of the gate: re-measured walls vary run to run and this bundle's claims are attributions, not rates. |
| **Known non-reproducible items** | `perf stat` / `perf record` fail on this host (exit 255, `perf_event_paranoid=4`) — a re-run must reproduce the **failure**, not a profile. The gdb sampler fails by design (`artifacts/gdb-attempt.txt`). `amd-smi metric -g 0 -m <METRIC>` raises `AmdSmiInvalidParameterException` on this build. |
| **Explicit non-claims to enforce** | No fix was implemented; no speedup is claimed (all gains are marked *projected*); no `IPC`/`cycles`/cache-miss figure exists in this bundle; no number comes from gdb; the ~20× Qwen ratio is S6's, not re-measured; `n_kv > 1024` was not traced; no cache size is named. |
| Gate results | AC-1 **PASS** · AC-2 **PASS with the §6 fallback** (perf denied verbatim; delivered via /proc + HIP-API + ltrace + strace) · AC-3 **PASS** · AC-4 **PASS** · AC-5 **PASS** · AC-6 **PASS** (`git diff --stat` empty, `build-hip` `d58ee239…`) · AC-7 **see `artifacts/check_bundle.txt`** · AC-8 **PASS** |


## 14. Sign-off — SIGNED (2026-12-11)

- **QAQC:** PASS (`glm-5.3`) — every derived artifact re-derived byte-identically;
  `perf` denial verified; 88/0 fixed point.
- **Audit:** PASS (`minimax-m3.1-flash`) — 11 pins, 68/68 hashes, the hotspot
  supported, the hypotheses honest, no invented IPC.
- **Corrections:** C-1/C-2/C-4 wording/values fixed (16-CU occupancy, launch
  family, H5 count); C-3 resolved by merging `main` (HO-021 now present).
- **Next:** **HO-STRATA-022** (performance fix) on Strata `strata-021-attn-scores`
  @ `23b4ba47b`, with the S21 C-2 `red[256]`/blockDim note carried.
