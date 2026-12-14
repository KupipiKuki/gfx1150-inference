# HO-STRATA-022 — DeepSeek performance fix: LM-head residency + fused decode

| Field | Value |
|---|---|
| **ID** | HO-STRATA-022 |
| **Type** | ARCHITECT_TO_CODER |
| **State** | **DONE** (2026-12-14, **SIGNED**) — decode 0.915→2.172 tok/s (2.37×); prompt 1.704→13.105 (7.7×); 0/48; 512 parity; gate 97/0. Approval `workflow/handoffs/HO-022-APPROVAL.md`; see §11, §13, §14 |
| **Created / updated (UTC)** | 2026-12-12 / 2026-12-12 |
| **From → To** | Architect → Primary Coder (`coder-primary`) |
| **Work package** | `strata-022-perf-fix` |
| **Branch (workflow)** | `wp/strata-022-perf-fix` / base `main` @ `1b177b4` |
| **Branch (Strata)** | `strata-022-perf-fix`, cut from `strata-021-attn-scores` @ `23b4ba47b` |
| **Priority / timebox** | P1 · 3 working days |
| **Predecessors** | HO-020 (diagnosis), HO-021 (attention fix) |
| **Decisions** | DEC-047, DEC-048, DEC-052, DEC-055, DEC-056, DEC-057 |

## 0. What this handoff does

S6 measured **0.88 tok/s** decode / **0.30 tok/s** prompt. The diagnosis
(HO-020) found the biggest safe wins: the **LM head is 43.4% of every token**
(146.8 ms Q6_K dequant of `output.weight` + 345.8 ms f32 GEMV, re-materialised
every token) and the block decode dequantises into a shared scratch **33.1%** of
the time. This handoff lands the **LM-head residency** (required, bit-exact) and
the **fused decode** (stretch, parity-gated), and re-measures attention on the
S21 kernel.

**No promise.** The gate is a measured improvement with bit-identical outputs,
not a target hit at any cost.

## 1. Scope (in)

### 1.1 Step A — LM-head residency (required)

- `output.weight` is Q6_K, **102,400 × 2048** (209,715,200 elements). Today it is
  dequantised to an f32 scratch and GEMV'd **once per generated token**.
- Dequantise it **once at load** into a resident device f32 buffer and use that
  for the LM-head GEMV. The values and the accumulation order are unchanged →
  **bit-exact**; the per-token 146.8 ms dequant disappears.
- Cost: ~**839 MB** more device memory (102,400 × 2048 × 4). Record the new GTT.

### 1.2 Step B — fused decode (stretch, parity-gated)

- Fuse the block decode into the GEMV so the **33.1%** dequant scratch is not
  re-materialised per call, **preserving the serial accumulation order**
  (bit-identical per value; no reassociation). If parity fails, **revert B** and
  keep A; report why.

### 1.3 Measure

- **Decode:** the S6 method (external differential: `--max-new 1` vs
  `--max-new 64`, wall clock), before and after, same host/session; report the
  three pairs and the median.
- **Prompt:** the 512/2048 slope (S6 method), before and after.
- **Attention re-measure (audit F-6):** on the S21 kernel (`23b4ba47b`), the
  `k_mha_decode` share at 1024 is **not** HO-020's 54.6% (that was pre-021);
  re-measure and record it. No claim, just the number.
- **Envelope:** GTT/RSS before/after; `dmesg` clean; no OOM.

## 2. Out of scope

- Grouped GEMM, expert cache, batching, speculation, context >4096, other
  families, serving/API.
- Any arithmetic change that breaks the parity gate; any performance claim
  beyond the measured profile; a promise of 2–3×.
- Rebuilding `build-hip/`.

## 3. Inputs

| Input | Path / hash |
|---|---|
| Strata base | `/home/kupipi/Documents/git/strata` @ `23b4ba47b` (`strata-021-attn-scores`) |
| Engine build | `build-deepseek/strata` `32ca569e…`; `build-hip` `d58ee239…` |
| Pack | Q4_K_M `f00ecd83…` |
| Diagnosis | HO-020 (`workflow/evidence/HO-STRATA-020/artifacts/call-site-budget.txt`, `hypotheses.md`) |
| S6 method | `workflow/evidence/HO-STRATA-017/scripts/` (`walltime_run.py`) |
| 512 prompt | `workflow/evidence/HO-STRATA-017/prompts/prompt_512.tokens` |
| Oracle | `/tmp/opencode/oracle_s5` (+ `LD_LIBRARY_PATH=/tmp/opencode/llama-ref/build/bin`) |

## 4. Acceptance criteria

| # | Criterion | Command / check | Expected |
|---|---|---|---|
| **AC-1** | Builds; patch applies | rebuild `build-deepseek`; `git apply --check 0007` on `0001…0006` | builds; applies |
| **AC-2** | **Step A** | code: `output.weight` dequantised once at load into a resident buffer; no per-token dequant of the head; trace/call-site budget shows the 146.8 ms class gone | demonstrable; +~839 MB GTT recorded |
| **AC-3** | **Parity (the gate)** | 0/48 at 16; **512-token 280==280**; Qwen 32 IDs; determinism | all identical |
| **AC-4** | **Measured decode** | before/after differential, same method | **≥1.10×** median; raw pairs reported; prompt rate reported |
| **AC-5** | Step B (stretch) | if implemented: parity holds and the measurement is reported; if not, say so and why | documented |
| **AC-6** | Envelope | GTT/RSS before/after; `dmesg` | recorded; no OOM/reset |
| **AC-7** | Attention re-measure (F-6) | `k_mha_decode` share on S21 at 1024 | recorded (not HO-020's 54.6%) |
| **AC-8** | Evidence gate | `check_bundle --strict` | PASS, fixed point |
| **AC-9** | Scope; no claim; staging | only `src/deepseek/**`; no perf claim beyond the profile; scripts stage to `/tmp` | demonstrable |

## 5. Evidence required

`workflow/evidence/HO-STRATA-022/`: `manifest.md`, `commands.log`,
`test-output.txt`, `artifacts/` (before/after decode pairs, prompt slopes, the
512 parity, the token gate, the Qwen regression, the call-site budget/trace, the
GTT/RSS/dmesg), `patches/0007-perf-fix.patch` + `apply-check.txt`, `hashes.txt`,
`hashes-notes.txt`.

The **before/after pair** must be from the same session/host; the **parity** is
the gate.

## 6. Guard rails

- Touch only `src/deepseek/**`. If a fix needs `src/core/**` or
  `src/program/**`, **stop and raise a deviation**.
- The fused path must preserve the serial accumulation order; a reassociation
  that changes the 0/48 gate is a failure, not a trade.
- Do not rebuild `build-hip/` (`d58ee239…`).
- Stage evidence to `/tmp` (DEC-055); never write into the bundle mid-run.
- No perf claim beyond the measured profile; no promise of 2–3×.
- Carry S21 **C-2**: the `red[256]` ↔ `blockDim.x = 256` coupling.

## 7. Dependencies / blockers

| Dependency | Owner | Status |
|---|---|---|
| Diagnosis | Architect | signed (HO-020) |
| Attention fix | Architect | signed (HO-021) |
| Owner target | Owner | accepted (DEC-057): A ~1.15×, B floor 1.49×/2–3× projected |
| Packs/oracle | environment | present |

## 8. Definition of Ready — MET

- [x] ID/type/from/to/title; branches and base named
- [x] Scope/out-of-scope explicit
- [x] Inputs linked
- [x] Every criterion has a command/check
- [x] Evidence requirements runnable
- [x] Guard rails explicit (parity gate, staging, scope)
- [x] Dependencies resolved
- [x] Priority/timebox set
- [x] No open `NEEDS_INFO`

## 9. Definition of Done

- [ ] AC-1…AC-9 run; raw output in `test-output.txt`
- [ ] Step A lands; the 146.8 ms per-token dequant is gone; ≥1.10× measured
- [ ] 0/48 at 16; 512 280==280; Qwen identical; determinism
- [ ] Envelope + attention re-measure recorded
- [ ] Patch 0007 exported and applies
- [ ] `check_bundle --strict` PASS, fixed point
- [ ] `CODER_DONE`; the `CODER_TO_QAQC` record attached

## 10. Signatures

| Role | Name/agent | Date | Decision |
|---|---|---|---|
| Sender (Architect) | `architect` (`opencode-go/deepseek-v4.1-flash`) | 2026-12-12 | **READY** |
| Receiver (Coder) | `coder-primary` (`alibaba-token-plan/qwen3.8-flash`) | 2026-12-12 | **ACCEPTED** — DoR validated (all items met); branches cut; parity gate understood as non-negotiable |

## 11. Log

- 2026-12-12 Architect: created `READY`. The diagnosis named the LM head and the
  per-token dequant; this handoff fixes them, with the 0/48 and 512 parity as the
  gate. The owner accepted the target (DEC-057).
- 2026-12-12 Coder: accepted; DoR validated against the file (all inputs present:
  base `23b4ba47b` clean; `build-deepseek/strata` = `32ca569e…`, `build-hip/strata`
  = `d58ee239…`; pack `f00ecd83…`; oracle `/tmp/opencode/oracle_s5` = `a9575ffd…`).
  Strata branch `strata-022-perf-fix` cut at `23b4ba47b`. `READY → IN_PROGRESS`.

## 12. Task map after this handoff

| Stage | Handoff | Gate | State |
|---|---|---|---|
| **Perf fix** | **this file** | measured ≥1.10×; 0/48; 512 parity | **READY** |
| OLMoE | HO-STRATA-018 (held) | tokenizer + family path | held until this closes |
| `qwen4exp` | after HO-022 | a baseline, no engine work | not written |

## 13. CODER_TO_QAQC record

| Field | Value |
|---|---|
| From → To | Primary Coder → QAQC |
| Date (UTC) | 2026-12-13 |
| Branch (workflow) | `wp/strata-022-perf-fix` |
| Branch (Strata) | `strata-022-perf-fix` @ `9e12096de4771778a85f898c348b1a60059827ce` (base `23b4ba47b`) |
| Evidence | `workflow/evidence/HO-STRATA-022/` (bundle; `check_bundle --strict` fixed point) |
| Gate results | 0/48 both configs; 512 oracle=r1=r2=280 both; Qwen 32 identical; decode **0.915 → 2.172 tok/s (2.37×)**; prompt **1.70 → 13.11 tok/s (7.7×)**; GTT peak 15,790 MB; dmesg clean |

- 2026-12-13 Coder: **CODER_DONE**. Step A (`d7ab58ab4`) dequantises
  `output.weight` once at load into a resident f32 buffer (800 MiB); the
  per-token head dequant is gone. Step B (`9e12096de`) fuses the block decode
  into the GEMV, order-preserving; full logits/layers byte-identical off vs on.
  Measured: decode **0.915 → 2.172 tok/s (2.37×)**; prompt **1.70 → 13.11
  tok/s (7.7×)**; 512 parity 280 both; 0/48 both; Qwen identical; GTT 15,790 MB.
  AC-7 (F-6): attention is **0.96%** at 1024 on the S21 kernel, not 54.6%.
  Note: the coder session hit its step cap and the **architect completed the
  final packaging** (harvest, manifest, hashes, gate) after the token plan was
  exhausted; the measurements are the coder's.

## 14. Sign-off — SIGNED (2026-12-14)

- **QAQC:** PASS (`opencode/nemotron-3.5-super-vl-free`) — pins, 97/0, 512 280,
  0/48, Qwen, one A/B pair (2.232), bit-identical, apply-check.
- **Audit:** PASS (`opencode-go/minimax-m3.1-flash`) — own A/B pair (2.245),
  both tree identities, bit-identical dumps, 88/88 hashes, 97/0 fixed point.
- **Result:** decode **0.915 → 2.172 tok/s (2.37×)**; prompt **1.704 → 13.105
  tok/s (7.7×)**; attention **0.96%** at 1024 on S21 (not 54.6%).
- **Conditions:** C-1 seat caveat (DEC-058/059); C-2 residual 839 MB scratch;
  C-3 S21 C-2 carried; C-4 architect-completed packaging; C-5 evidence-coverage
  gaps and the cleaned oracle binary (reference lines in HO-016).
- **Merge:** PR to `main`; Strata `strata-022-perf-fix` @ `9e12096de`.
