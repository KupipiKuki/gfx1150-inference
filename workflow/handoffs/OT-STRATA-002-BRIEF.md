# OT-STRATA-002 — auditor brief (self-contained)

**Mode:** `handoff-only` capable (DEC-051/052). You are the **auditor** for a
project-level audit. You do not implement or modify anything; you verify and
report.

**Read first:** `workflow/handoffs/OT-STRATA-002.md` (the scope and the eight
questions), `workflow/REPO_CLEANUP_2026-12-11.md`, `workflow/STATUS.md`,
`workflow/DECISIONS.md` (DEC-001…055), and `workflow/HANDOFF_CONTRACT.md` §8.

---

## 1. Role and hard rules

- You write **one** file: `workflow/reports/audit/PROJECT-AUDIT-2026-12-11.md`.
- You do not modify code, tests, docs, config, `STATUS.md`, `DECISIONS.md`, the
  handoffs, or the evidence bundles.
- Re-derive, do not trust. A cited number is verified by running the command or
  re-hashing the file.
- A finding needs the exact artifact/line/hash. "Looks fine" is not a verdict.
- State what you did **not** verify and why.

## 2. The project in one paragraph

Strata (Route 2, pinned patch overlay) on gfx1150. Qwen3.6-35B-A3B is the signed
baseline (32 tokens, ~20 tok/s). DeepSeek-MoE-16B completed the S1–S7 chain:
recognition/geometry (HO-012), layer parity (HO-014/015), exact token parity
(HO-016, 0/48), support flip, baseline (HO-017: **0.88 tok/s decode / 0.30
prompt**, GTT order 15 GB), then two memory-safety fixes found later (**HO-019**
context fit guard; **HO-021** attention score buffer, 512 parity 280==280) and a
performance diagnosis (**HO-020**: GPU-bound 87%, LM head 43.4%/token). OLMoE is
held; `qwen4exp` is unmeasured; the performance fix (HO-022) is not written.

## 3. Current pins

| Item | Value |
|---|---|
| Workflow `main` | `080b4f2` (at handoff) |
| Strata | `strata-021-attn-scores` @ `23b4ba47b` |
| `build-hip/strata` | `d58ee2398596d1a100c15d5b9459e24bd86854cb5e5fb7ce88dbc6c7ed9f5858` |
| `build-deepseek/strata` | `32ca569e97e5f366084c5f60c146399c4b7bcff2f6ecc99ecf3b99d194fb32c3` |
| DeepSeek pack | Q4_K_M `f00ecd83…` |
| External dumps | `/tmp/opencode/HO-STRATA-016-dumps/` (12 files, pinned by digest) |
| Exact-f32 pack | `/tmp/opencode/deepseek-moe-16b-f32.gguf` (65.5 GB) |

## 4. What to verify, and how

### 4.1 The support claim
- HO-016 approval + QAQC + audit + bundle: 0/48, the 512-token parity (HO-021),
  the flip both ways (`HO-016/artifacts/flip.txt`, `flip-no-engine.txt`).
- Is the owner acceptance recorded? (OT-STRATA-001 accepted the *build/support*
  portion; the DeepSeek claim is architect-signed.)
- Is the 4096-context boundary stated as not live-tested?

### 4.2 Evidence integrity
- For each signed bundle: `check_bundle --strict` (expect the recorded count),
  `sha256sum -c hashes.txt`, `verdict_check.py` where present.
- Compare the approval's numbers with the bundle. Known drifts to check:
  HO-016 82→86→88; HO-020 88 (a hash-composition correction); the `hashes-notes`
  "exactly" wording.
- Any citation to a missing/changed file?

### 4.3 Memory safety
- HO-019: `grep -n "context fit guard" src/deepseek/ds_engine.cu`; the 5/5 cases.
- HO-021: `grep -rn "scores\[256\]" src/deepseek/` → exit 1; the dynamic shared
  size chain (`n_kv*4 ≤ 16384`).
- **Sweep** for other fixed-size arrays indexed by context (e.g. `red[256]`);
  S21 C-2 is the known note.

### 4.4 The baseline
- HO-017: the decode differential (0.882/0.893/0.884 → 0.88), the prompt slope
  (1536/5180.727 → 0.30), GTT order 15 GB, `VmHWM` 10.36 GiB, dmesg clean.
- The method (external differential; `perf` denied, `paranoid=4`) and the
  "order 15 GB" wording.

### 4.5 The diagnosis
- HO-020: re-derive `analyze_trace.py` (87.0% busy, 52.6% `k_f32_matvec`, 33.1%
  dequant), `call_site_budget.py` (20 OK/0 BAD), `per_position.py` (knee 497,
  26.17→66.87 µs).
- Are the recommendations bounded and free of a performance claim?

### 4.6 Plan vs execution
- `planning/strata-engine/13-family-support-test-plan.md` S0–S7 vs the handoffs.
- Unmet: M0–M2 (Route 2 instead), OLMoE, `qwen4exp`, owner acceptance.

### 4.7 Process
- DEC-049/052/054 (seats), DEC-053 (transcription), DEC-055 (evidence staging).
- The step-cap/packaging failures; the count drift; the board staleness
  (`STATUS.md` prose is dated 2026-11-25; HO-001/014/015 next-actions are stale).
- The unmerged branches (`workflow/handoff-only`, `docs/session-handoff-2026-11-23`)
  and the stale "free endpoint" claim in `14-local-agent-seats.md`.

### 4.8 Repo hygiene
- `REPO_CLEANUP_2026-12-11.md` vs the actual repos (branches, sizes, what was
  pruned).
- Is anything pruned that the evidence needs? (`build-noengine` was regenerable.)
- Are the external `/tmp` inputs still pinned?

## 5. Report

Write `workflow/reports/audit/PROJECT-AUDIT-2026-12-11.md` using the skeleton in
OT-STRATA-002 §6. Verdict: **PASS / PASS WITH CONDITIONS / FAIL**. Findings by
severity, each with evidence and an owner. A "what the owner must decide" list.

## 6. Stop conditions

- A command cannot run (missing file, no GPU, permission): record it as
  **NOT VERIFIED** with the exact error; do not invent.
- A bundle hash fails: **Blocker**, with the artifact and the expected/actual.
- A claim has no artifact: **Major**, with the claim's location.
- A finding is a difference of opinion, not evidence: record it as an
  observation, not a defect.

## 7. First action

```sh
cd /home/kupipi/Documents/git/gfx1150-inference
git log --oneline -1
git status --porcelain
python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-016 --strict
python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-017 --strict
python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-019 --strict
python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-020 --strict
python3 workflow/tools/check_bundle.py workflow/evidence/HO-STRATA-021 --strict
```
