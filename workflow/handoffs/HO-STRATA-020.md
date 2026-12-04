# HO-STRATA-020 — DeepSeek performance diagnosis (find the 0.88 tok/s hotspot)

| Field | Value |
|---|---|
| **ID** | HO-STRATA-020 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **READY** (2026-12-04) — diagnosis only; **no source change** |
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

- [ ] AC-1…AC-8 run; raw output in `test-output.txt`
- [ ] CPU + GPU profiles captured; the hotspot named with evidence
- [ ] Code-path classification with line citations
- [ ] ≥3 ranked hypotheses; one recommended fix with expected gain/risk/effort
- [ ] `check_bundle --strict` PASS, fixed point
- [ ] `CODER_DONE`; the `CODER_TO_QAQC` record attached

## 10. Signatures

| Role | Name/agent | Date | Decision |
|---|---|---|---|
| Sender (Architect) | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-12-04 | **READY** |
| Receiver (Coder) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | | |

## 11. Log

- 2026-12-04 Architect: created `READY`. The baseline is measured; the hotspot
  is not. Diagnose first.

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **Perf diagnosis** | **this file** | hotspot + ranked fixes, no source change | **READY** |
| Perf fix | HO-STRATA-021 (on the diagnosis) | a measured improvement, 0/48 unchanged | not written |
| OLMoE | HO-STRATA-018 (held) | tokenizer + family path (DEC-032) | held |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder → QAQC |
| Date (UTC) | |
| Branch (workflow) | `wp/strata-020-perf-diagnosis` |
| Strata | read-only `20bd0c5b1` |
| Evidence | `workflow/evidence/HO-STRATA-020/` |
| Gate results | |
